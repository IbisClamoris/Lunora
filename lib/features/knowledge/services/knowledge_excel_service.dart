import 'dart:io';

import 'package:excel_community/excel_community.dart';
import 'package:file_picker/file_picker.dart';

import '../repositories/knowledge_repository.dart';
import '../../../core/import_export/models/spreadsheet_document.dart';
import '../../../core/import_export/services/excel_service.dart';

class KnowledgeExcelService {
  KnowledgeExcelService._();
  static final instance = KnowledgeExcelService._();

  Future<Uri?> exportEntries() async {
    final repository = KnowledgeRepository.instance;
    final entries = await repository.getAll();

    final records = <List<Object?>>[
      [
        'ID',
        'Название',
        'Содержимое',
        'Категория',
        'Теги',
        'Источник',
        'Создано',
        'Обновлено',
      ],
    ];
    final links = <List<Object?>>[
      ['Entry ID', 'Название', 'URL'],
    ];
    final attachments = <List<Object?>>[
      ['Entry ID', 'Имя файла', 'Размер (байт)', 'Примечание'],
    ];

    for (final entry in entries) {
      records.add([
        entry.id,
        entry.title,
        entry.content,
        entry.category,
        entry.tags.join(', '),
        entry.sourceUrl ?? '',
        entry.createdAt.toIso8601String(),
        entry.updatedAt.toIso8601String(),
      ]);

      for (final link in await repository.getLinks(entry.id)) {
        links.add([entry.id, link.title, link.url]);
      }

      for (final file in await repository.getAttachments(entry.id)) {
        attachments.add([
          entry.id,
          file.fileName,
          file.fileSize,
          'Файл хранится отдельно в данных Lunora',
        ]);
      }
    }

    final file = await ExcelService.instance.exportWorkbook(
      fileName: 'Lunora_Knowledge_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      sourceModule: 'knowledge',
      sheets: [
        SpreadsheetSheetData(name: 'Записи', rows: records),
        SpreadsheetSheetData(name: 'Ссылки', rows: links),
        SpreadsheetSheetData(name: 'Вложения', rows: attachments),
      ],
    );

    return file.uri;
  }

  Future<int> importEntriesFromDocument(SpreadsheetDocument document) async {
    SpreadsheetSheetData? findSheet(String name) {
      for (final sheet in document.sheets) {
        if (sheet.name.trim().toLowerCase() == name.toLowerCase()) return sheet;
      }
      return null;
    }
    final sheet = findSheet('Записи') ??
        (document.sheets.isNotEmpty ? document.sheets.first : null);
    if (sheet == null || sheet.rows.length < 2) {
      throw const FormatException('В книге нет строк с записями.');
    }
    final headers = sheet.rows.first.map((v) => v?.toString().trim() ?? '').toList();
    int col(String name) => headers.indexWhere((h) => h.toLowerCase() == name.toLowerCase());
    String value(List<Object?> row, String name) {
      final index = col(name);
      return index < 0 || index >= row.length ? '' : row[index]?.toString() ?? '';
    }
    if (col('Название') < 0) throw const FormatException('Не найден столбец «Название».');
    final idMap = <String, String>{};
    final repository = KnowledgeRepository.instance;
    var count = 0;
    for (final row in sheet.rows.skip(1)) {
      final title = value(row, 'Название').trim();
      if (title.isEmpty) continue;
      final created = await repository.create(
        title: title,
        content: value(row, 'Содержимое'),
        category: value(row, 'Категория').trim().isEmpty ? 'Другое' : value(row, 'Категория'),
        tags: value(row, 'Теги').split(RegExp(r'[,;]')).map((s) => s.trim()).where((s) => s.isNotEmpty).toSet().toList(),
        sourceUrl: value(row, 'Источник').trim().isEmpty ? null : value(row, 'Источник'),
      );
      final oldId = value(row, 'ID').trim();
      if (oldId.isNotEmpty) idMap[oldId] = created.id;
      count++;
    }
    final linksSheet = findSheet('Ссылки');
    if (linksSheet != null && linksSheet.rows.length > 1) {
      final linkHeaders = linksSheet.rows.first.map((v) => v?.toString().trim() ?? '').toList();
      int linkCol(String name) => linkHeaders.indexWhere((h) => h.toLowerCase() == name.toLowerCase());
      String linkValue(List<Object?> row, String name) {
        final index = linkCol(name);
        return index < 0 || index >= row.length ? '' : row[index]?.toString() ?? '';
      }
      for (final row in linksSheet.rows.skip(1)) {
        final entryId = idMap[linkValue(row, 'Entry ID').trim()];
        final url = linkValue(row, 'URL').trim();
        if (entryId == null || url.isEmpty) continue;
        await repository.addLink(entryId, title: linkValue(row, 'Название'), url: url);
      }
    }
    return count;
  }

  Future<int> importEntries() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
    );
    if (picked == null) return 0;
    final bytes = await picked.xFile.readAsBytes();
    final workbook = Excel.decodeBytes(bytes);
    final sheet =
        workbook.tables['Записи'] ??
        (workbook.tables.isNotEmpty ? workbook.tables.values.first : null);
    if (sheet == null || sheet.rows.length < 2)
      throw const FormatException('В книге нет строк с записями.');
    final headers = sheet.rows.first
        .map((c) => c?.value?.toString().trim() ?? '')
        .toList();
    int col(String name) =>
        headers.indexWhere((h) => h.toLowerCase() == name.toLowerCase());
    String value(List<Data?> row, String name) {
      final i = col(name);
      return i < 0 || i >= row.length ? '' : row[i]?.value?.toString() ?? '';
    }

    if (col('Название') < 0)
      throw const FormatException('Не найден столбец «Название».');
    final idMap = <String, String>{};
    final repository = KnowledgeRepository.instance;
    var count = 0;
    for (final row in sheet.rows.skip(1)) {
      final title = value(row, 'Название').trim();
      if (title.isEmpty) continue;
      final created = await repository.create(
        title: title,
        content: value(row, 'Содержимое'),
        category: value(row, 'Категория').trim().isEmpty
            ? 'Другое'
            : value(row, 'Категория'),
        tags: value(row, 'Теги')
            .split(RegExp(r'[,;]'))
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toSet()
            .toList(),
        sourceUrl: value(row, 'Источник').trim().isEmpty
            ? null
            : value(row, 'Источник'),
      );
      final oldId = value(row, 'ID').trim();
      if (oldId.isNotEmpty) idMap[oldId] = created.id;
      count++;
    }
    final linksSheet = workbook.tables['Ссылки'];
    if (linksSheet != null && linksSheet.rows.length > 1) {
      final linkHeaders = linksSheet.rows.first
          .map((c) => c?.value?.toString().trim() ?? '')
          .toList();
      int linkCol(String name) =>
          linkHeaders.indexWhere((h) => h.toLowerCase() == name.toLowerCase());
      String linkValue(List<Data?> row, String name) {
        final i = linkCol(name);
        return i < 0 || i >= row.length ? '' : row[i]?.value?.toString() ?? '';
      }

      for (final row in linksSheet.rows.skip(1)) {
        final entryId = idMap[linkValue(row, 'Entry ID').trim()];
        final url = linkValue(row, 'URL').trim();
        if (entryId == null || url.isEmpty) continue;
        await repository.addLink(
          entryId,
          title: linkValue(row, 'Название'),
          url: url,
        );
      }
    }
    return count;
  }
}
