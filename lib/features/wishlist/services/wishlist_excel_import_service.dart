import 'dart:convert';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/database.dart';
import '../../../core/import_export/models/import_result.dart';
import '../../../core/import_export/models/spreadsheet_document.dart';

class WishlistExcelImportService {
  WishlistExcelImportService._();
  static final WishlistExcelImportService instance = WishlistExcelImportService._();
  static const Uuid _uuid = Uuid();

  Future<ImportResult> importWorkbook(SpreadsheetDocument document) async {
    try {
      final sheet = _findSheet(document, ['Желания', 'Мой вишлист']);
      if (sheet == null) {
        return ImportResult.failure(message: 'В книге не найден лист «Желания».');
      }
      final rows = _readRows(sheet, headerRow: sheet.rows.length > 7 ? 7 : 1);
      if (rows.isEmpty) {
        return ImportResult.failure(message: 'Лист «Желания» не содержит записей.');
      }

      final db = await LunoraDatabase.instance.database;
      var imported = 0;
      var skipped = 0;
      await db.transaction((txn) async {
        final existing = await txn.query('wishlist_entries');
        final ids = existing.map((r) => r['id']?.toString() ?? '').toSet();
        final signatures = existing.map((r) => _signature(
          r['title']?.toString() ?? '',
          r['category']?.toString() ?? '',
          r['desired_date']?.toString() ?? '',
          r['price'],
        )).toSet();

        for (final row in rows) {
          final title = _string(row, ['Название', 'Желание']);
          if (title.isEmpty) { skipped++; continue; }
          final sourceId = _string(row, ['ID']);
          final desiredDate = _date(_value(row, ['Желаемая дата']));
          final price = _number(_value(row, ['Цена']));
          final category = _string(row, ['Категория']);
          final signature = _signature(title, category, desiredDate?.toIso8601String() ?? '', price);
          final id = sourceId.isEmpty ? 'excel_wishlist_${_uuid.v4()}' : 'excel_wishlist_$sourceId';
          if (ids.contains(id) || signatures.contains(signature)) { skipped++; continue; }

          final tagsValue = _string(row, ['Теги']);
          final tags = _tags(tagsValue);
          final purchased = _boolean(_value(row, ['Куплено']));
          final createdAt = _date(_value(row, ['Дата создания'])) ?? DateTime.now();
          final updatedAt = _date(_value(row, ['Дата обновления'])) ?? createdAt;
          await txn.insert('wishlist_entries', {
            'id': id,
            'title': title,
            'description': _string(row, ['Описание']),
            'image_path': null,
            'category': category.isEmpty ? 'Без категории' : category,
            'tags': jsonEncode(tags),
            'price': price,
            'currency': _string(row, ['Валюта']),
            'source_url': _emptyToNull(_string(row, ['Ссылка', 'Ссылка на источник'])),
            'priority': _priority(_string(row, ['Приоритет'])),
            'desired_date': desiredDate?.toIso8601String(),
            'is_purchased': purchased ? 1 : 0,
            'purchased_at': _date(_value(row, ['Дата покупки']))?.toIso8601String(),
            'notes': _string(row, ['Заметки']),
            'sort_order': _integer(_value(row, ['Порядок'])) ?? 0,
            'created_at': createdAt.toIso8601String(),
            'updated_at': updatedAt.toIso8601String(),
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
          ids.add(id);
          signatures.add(signature);
          imported++;
        }
      });
      return ImportResult.success(
        importedCount: imported,
        message: 'Вишлист: импортировано $imported желаний, пропущено $skipped.',
      );
    } catch (error) {
      return ImportResult.failure(message: 'Не удалось импортировать вишлист.', errors: [error.toString()]);
    }
  }

  SpreadsheetSheetData? _findSheet(SpreadsheetDocument doc, List<String> names) {
    for (final sheet in doc.sheets) {
      if (names.any((name) => _normalize(name) == _normalize(sheet.name))) return sheet;
    }
    return null;
  }

  List<Map<String, Object?>> _readRows(SpreadsheetSheetData sheet, {required int headerRow}) {
    if (sheet.rows.length < headerRow) return [];
    final headers = sheet.rows[headerRow - 1].map((v) => _normalize(v?.toString() ?? '')).toList();
    final result = <Map<String, Object?>>[];
    for (final cells in sheet.rows.skip(headerRow)) {
      final row = <String, Object?>{};
      for (var i = 0; i < headers.length && i < cells.length; i++) {
        if (headers[i].isNotEmpty) row[headers[i]] = cells[i];
      }
      if (row.values.any((v) => v != null && v.toString().trim().isNotEmpty)) result.add(row);
    }
    return result;
  }

  Object? _value(Map<String, Object?> row, List<String> names) {
    for (final name in names) { final key = _normalize(name); if (row.containsKey(key)) return row[key]; }
    return null;
  }
  String _string(Map<String, Object?> row, List<String> names) => _value(row, names)?.toString().trim() ?? '';
  String _normalize(String value) => value.trim().toLowerCase().replaceAll('ё', 'е').replaceAll(RegExp(r'\\s+'), ' ');
  String _signature(String title, String category, String date, Object? price) =>
      '${_normalize(title)}|${_normalize(category)}|$date|${price ?? ''}';
  String? _emptyToNull(String value) => value.isEmpty ? null : value;
  int? _integer(Object? value) => value is num ? value.toInt() : int.tryParse(value?.toString() ?? '');
  double? _number(Object? value) {
    if (value is num) return value.toDouble();
    return double.tryParse((value?.toString() ?? '').replaceAll(',', '.'));
  }
  bool _boolean(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    return ['да', 'yes', 'true', '1', 'куплено', '✓'].contains(_normalize(value?.toString() ?? ''));
  }
  String _priority(String value) {
    final v = _normalize(value);
    if (v == 'high' || v.contains('высок')) return 'high';
    if (v == 'low' || v.contains('низк')) return 'low';
    return 'normal';
  }
  List<String> _tags(String value) {
    if (value.isEmpty) return [];
    try {
      final decoded = jsonDecode(value);
      if (decoded is List) return decoded.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
    } catch (_) {}
    return value.split(RegExp(r'[,;]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  }
  DateTime? _date(Object? value) {
    if (value is DateTime) return value;
    if (value is num) return DateTime(1899, 12, 30).add(Duration(days: value.floor()));
    if (value == null || value.toString().trim().isEmpty) return null;
    final parsed = DateTime.tryParse(value.toString());
    if (parsed != null) return parsed;
    final m = RegExp(r'^(\\d{1,2})[./-](\\d{1,2})[./-](\\d{4})$').firstMatch(value.toString().trim());
    if (m != null) return DateTime(int.parse(m.group(3)!), int.parse(m.group(2)!), int.parse(m.group(1)!));
    return null;
  }
}
