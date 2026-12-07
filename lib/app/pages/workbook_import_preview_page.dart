import 'package:flutter/material.dart';

import '../../core/import_export/models/spreadsheet_document.dart';
import '../../core/import_export/models/import_result.dart';

typedef WorkbookImportCallback = Future<ImportResult> Function();

class WorkbookImportPreviewPage extends StatefulWidget {
  final SpreadsheetDocument document;
  final String title;
  final WorkbookImportCallback onImport;

  const WorkbookImportPreviewPage({
    super.key,
    required this.document,
    required this.title,
    required this.onImport,
  });

  @override
  State<WorkbookImportPreviewPage> createState() =>
      _WorkbookImportPreviewPageState();
}

class _WorkbookImportPreviewPageState extends State<WorkbookImportPreviewPage> {
  bool _isImporting = false;
  String? _error;

  Future<void> _confirmImport() async {
    if (_isImporting) return;
    setState(() {
      _isImporting = true;
      _error = null;
    });
    try {
      final result = await widget.onImport();
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _isImporting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final document = widget.document;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Card(
                  child: ListTile(
                    leading: Icon(Icons.description_outlined,
                        color: theme.colorScheme.primary),
                    title: Text(document.sourceFileName,
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                      '${document.sheetCount} листов · ${document.totalRowCount} строк включая заголовки',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.preview_outlined,
                        color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Text('Предпросмотр содержимого',
                        style: theme.textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: 8),
                ...document.sheets.map(_buildSheet),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(_error!,
                        style: TextStyle(
                            color: theme.colorScheme.onErrorContainer)),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  'Данные пока не сохранены. Импорт начнётся только после подтверждения.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isImporting
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Отмена'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: _isImporting ? null : _confirmImport,
                      icon: _isImporting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.file_download_done_outlined),
                      label: Text(_isImporting ? 'Импортируем…' : 'Импортировать'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSheet(SpreadsheetSheetData sheet) {
    final theme = Theme.of(context);
    final previewRows = sheet.rows.take(6).toList();
    final columnCount = sheet.columnCount.clamp(1, 8).toInt();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(sheet.name,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700)),
                ),
                Text('${sheet.rows.length} строк · ${sheet.columnCount} столбцов',
                    style: theme.textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 10),
            if (sheet.rows.isEmpty)
              const Text('Лист пуст.')
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowHeight: 38,
                  dataRowMinHeight: 34,
                  dataRowMaxHeight: 52,
                  columnSpacing: 18,
                  columns: List.generate(
                    columnCount,
                    (index) => DataColumn(
                      label: Text(
                        _cell(sheet.rows.first, index),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  rows: previewRows.skip(1).map((row) {
                    return DataRow(
                      cells: List.generate(
                        columnCount,
                        (index) => DataCell(
                          SizedBox(
                            width: 130,
                            child: Text(_cell(row, index),
                                maxLines: 2, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            if (sheet.rows.length > previewRows.length)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Показаны первые ${previewRows.length - 1} записей из ${sheet.rows.length - 1}.',
                    style: theme.textTheme.bodySmall),
              ),
          ],
        ),
      ),
    );
  }

  String _cell(List<Object?> row, int index) {
    if (index >= row.length) return '';
    return row[index]?.toString() ?? '';
  }
}
