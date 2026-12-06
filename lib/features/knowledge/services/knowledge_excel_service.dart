import 'dart:io';
import 'dart:typed_data';

import 'package:excel_community/excel_community.dart';
import 'package:file_picker/file_picker.dart';

import '../../../core/storage/storage_service.dart';
import '../../../core/import_export/models/import_result.dart';
import '../../../core/import_export/models/spreadsheet_document.dart';
import '../repositories/knowledge_repository.dart';

class KnowledgeExcelService {
  KnowledgeExcelService._();
  static final instance = KnowledgeExcelService._();

  Future<Uri?> exportEntries() async {
    final repository = KnowledgeRepository.instance;
    final entries = await repository.getAll();
    final workbook = Excel.createExcel();
    workbook.rename('Sheet1', 'Записи');
    final records = workbook['Записи'];
    records.appendRow(
      [
        'ID',
        'Название',
        'Содержимое',
        'Категория',
        'Теги',
        'Источник',
        'Создано',
        'Обновлено',
      ].map(TextCellValue.new).toList(),
    );
    final links = workbook['Ссылки'];
    links.appendRow(
      ['Entry ID', 'Название', 'URL'].map(TextCellValue.new).toList(),
    );
    final attachments = workbook['Вложения'];
    attachments.appendRow(
      [
        'Entry ID',
        'Имя файла',
        'Размер (байт)',
        'Примечание',
      ].map(TextCellValue.new).toList(),
    );
    for (final entry in entries) {
      records.appendRow([
        TextCellValue(entry.id),
        TextCellValue(entry.title),
        TextCellValue(entry.content),
        TextCellValue(entry.category),
        TextCellValue(entry.tags.join(', ')),
        TextCellValue(entry.sourceUrl ?? ''),
        TextCellValue(entry.createdAt.toIso8601String()),
        TextCellValue(entry.updatedAt.toIso8601String()),
      ]);
      for (final link in await repository.getLinks(entry.id)) {
        links.appendRow([
          TextCellValue(entry.id),
          TextCellValue(link.title),
          TextCellValue(link.url),
        ]);
      }
      for (final file in await repository.getAttachments(entry.id)) {
        attachments.appendRow([
          TextCellValue(entry.id),
          TextCellValue(file.fileName),
          IntCellValue(file.fileSize),
          TextCellValue('Файл хранится отдельно в данных Lunora'),
        ]);
      }
    }
    final bytes = workbook.encode();
    if (bytes == null) throw StateError('Не удалось сформировать XLSX.');
    final dir = await StorageService.instance.exportsDirectory;
    final defaultName =
        'Lunora_Knowledge_${DateTime.now().millisecondsSinceEpoch}.xlsx';
    final file = File(dir.path + Platform.pathSeparator + defaultName);
    await file.writeAsBytes(Uint8List.fromList(bytes), flush: true);
    return file.uri;
  }

  Future<ImportResult> importDocument(SpreadsheetDocument document) async {
    final recordsSheet = document.sheets.where(
      (sheet) => sheet.name.trim().toLowerCase() == 'записи',
    ).firstOrNull;
    if (recordsSheet == null || recordsSheet.rows.length < 2) {
      return ImportResult.failure(
        message: 'В книге нет листа «Записи» с данными.',
      );
    }

    final headers = recordsSheet.rows.first
        .map((cell) => cell?.toString().trim() ?? '')
        .toList();
    int column(String name) =>
        headers.indexWhere((header) => header.toLowerCase() == name.toLowerCase());
    String value(List<Object?> row, String name) {
      final index = column(name);
      return index < 0 || index >= row.length
          ? ''
          : row[index]?.toString() ?? '';
    }

    if (column('Название') < 0) {
      return ImportResult.failure(
        message: 'Не найден столбец «Название».',
      );
    }

    final idMap = <String, String>{};
    final repository = KnowledgeRepository.instance;
    var count = 0;
    for (final row in recordsSheet.rows.skip(1)) {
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
            .map((tag) => tag.trim())
            .where((tag) => tag.isNotEmpty)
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

    final linksSheet = document.sheets.where(
      (sheet) => sheet.name.trim().toLowerCase() == 'ссылки',
    ).firstOrNull;
    if (linksSheet != null && linksSheet.rows.length > 1) {
      final linkHeaders = linksSheet.rows.first
          .map((cell) => cell?.toString().trim() ?? '')
          .toList();
      int linkColumn(String name) => linkHeaders.indexWhere(
        (header) => header.toLowerCase() == name.toLowerCase(),
      );
      String linkValue(List<Object?> row, String name) {
        final index = linkColumn(name);
        return index < 0 || index >= row.length
            ? ''
            : row[index]?.toString() ?? '';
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

    return ImportResult.success(
      importedCount: count,
      message: 'Импортировано записей базы знаний: $count.',
    );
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
