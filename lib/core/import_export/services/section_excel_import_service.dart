import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:lunora/core/database/database.dart';
import 'package:lunora/core/import_export/models/import_result.dart';
import 'package:lunora/core/import_export/models/spreadsheet_document.dart';

/// Restores rows from workbooks created by SectionExcelExportService.
/// Only explicitly allow-listed tables and columns can be written.
class SectionExcelImportService {
  SectionExcelImportService._();

  static final SectionExcelImportService instance = SectionExcelImportService._();

  static const Map<String, List<String>> _sectionTables = {
    'wishlist': ['wishlist_entries'],
    'habits': ['habits', 'habit_completions'],
    'collections': ['collections', 'collection_items', 'record_links'],
  };

  static const Map<String, String> _sheetTables = {
    'Желания': 'wishlist_entries',
    'Привычки': 'habits',
    'Отметки выполнения': 'habit_completions',
    'Коллекции': 'collections',
    'Элементы коллекций': 'collection_items',
    'Связи записей': 'record_links',
  };

  Future<ImportResult> importWorkbook({
    required String sectionKey,
    required SpreadsheetDocument document,
  }) async {
    final tables = _sectionTables[sectionKey];
    if (tables == null) {
      return ImportResult.failure(
        message: 'Импорт Excel не поддерживается для этого раздела.',
      );
    }

    final database = await LunoraDatabase.instance.database;
    var importedCount = 0;
    var skippedCount = 0;

    try {
      await database.transaction((transaction) async {
        for (final sheet in document.sheets) {
          final table = _sheetTables[sheet.name.trim()];
          if (table == null || !tables.contains(table)) continue;
          if (sheet.rows.length < 2) continue;

          final schema = await transaction.rawQuery(
            'PRAGMA table_info($table)',
          );
          final allowedColumns = schema
              .map((column) => column['name']?.toString() ?? '')
              .where((name) => name.isNotEmpty)
              .toSet();
          final headers = sheet.rows.first
              .map((value) => value?.toString().trim() ?? '')
              .toList();
          final columns = headers.map(_columnName).toList();

          if (columns.any((column) => column == null || !allowedColumns.contains(column))) {
            throw FormatException(
              'Структура листа «${sheet.name}» не соответствует формату экспорта Lunora.',
            );
          }

          for (final cells in sheet.rows.skip(1)) {
            final row = <String, Object?>{};
            for (var index = 0; index < columns.length; index++) {
              final column = columns[index]!;
              final value = index < cells.length ? cells[index] : null;
              row[column] = value;
            }
            if (row.values.every(
              (value) => value == null || value.toString().trim().isEmpty,
            )) {
              skippedCount++;
              continue;
            }

            final id = row['id']?.toString().trim() ?? '';
            if (id.isEmpty) {
              skippedCount++;
              continue;
            }

            final inserted = await transaction.insert(
              table,
              row,
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
            if (inserted > 0) {
              importedCount++;
            } else {
              skippedCount++;
            }
          }
        }
      });

      if (importedCount == 0 && skippedCount == 0) {
        return ImportResult.failure(
          message: 'В книге не найдены листы этого раздела.',
        );
      }

      return ImportResult.success(
        importedCount: importedCount,
        message: 'Импортировано записей: $importedCount. Пропущено: $skippedCount.',
      );
    } catch (error) {
      return ImportResult.failure(
        message: 'Не удалось восстановить данные из Excel.',
        errors: [error.toString()],
      );
    }
  }

  String? _columnName(String header) {
    final normalized = header.trim().toLowerCase();
    const known = <String, String>{
      'id': 'id',
      'name': 'name',
      'title': 'title',
    };
    if (known.containsKey(normalized)) return known[normalized];

    // Export headers are humanized snake_case names. Match only a reversible
    // ASCII representation so arbitrary user-provided headers cannot become
    // SQL identifiers.
    final candidate = normalized
        .replaceAll(RegExp(r'[^a-z0-9 ]'), '')
        .replaceAll(RegExp(r'\s+'), '_');
    if (RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(candidate)) return candidate;
    return null;
  }
}
