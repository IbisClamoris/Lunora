import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'package:lunora/core/database/database.dart';
import 'package:lunora/core/import_export/models/spreadsheet_document.dart';
import 'package:lunora/core/import_export/services/excel_service.dart';
import 'package:lunora/core/import_export/services/section_excel_import_service.dart';
import 'package:lunora/app/pages/workbook_import_preview_page.dart';
import 'package:lunora/core/localization/lunora_localization.dart';

import '../services/finance_excel_import_service.dart';

class FinanceExcelImportPage extends StatefulWidget {
  const FinanceExcelImportPage({super.key});

  @override
  State<FinanceExcelImportPage> createState() => _FinanceExcelImportPageState();
}

class _FinanceExcelImportPageState extends State<FinanceExcelImportPage> {
  bool _isImporting = false;
  String? _selectedFileName;

  Future<Map<String, int>> _financeCounts() async {
    final db = await LunoraDatabase.instance.database;
    const tables = {
      'accounts': 'finance_accounts',
      'categories': 'finance_categories',
      'transactions': 'finance_transactions',
      'debts': 'finance_debts',
      'budgets': 'finance_budgets',
      'savingsGoals': 'finance_savings_goals',
    };
    final counts = <String, int>{};
    for (final entry in tables.entries) {
      final rows = await db.rawQuery('SELECT COUNT(*) AS count FROM ${entry.value}');
      counts[entry.key] = (rows.first['count'] as num?)?.toInt() ?? 0;
    }
    return counts;
  }

  Future<FinanceExcelImportResult> _importSectionWorkbook(SpreadsheetDocument document) async {
    final before = await _financeCounts();
    final result = await SectionExcelImportService.instance.importWorkbook(
      sectionKey: 'finance',
      document: document,
    );
    if (!result.success) {
      throw Exception([
        result.message,
        ...result.errors,
      ].where((part) => part.trim().isNotEmpty).join('\n'));
    }
    final after = await _financeCounts();
    int added(String key) => ((after[key] ?? 0) - (before[key] ?? 0)).clamp(0, 1 << 30).toInt();
    return FinanceExcelImportResult(
      accounts: added('accounts'),
      categories: added('categories'),
      transactions: added('transactions'),
      debts: added('debts'),
      budgets: added('budgets'),
      savingsGoals: added('savingsGoals'),
      skippedTransactions: 0,
    );
  }

  Future<void> _selectAndImport() async {
    if (_isImporting) return;

    setState(() {
      _isImporting = true;
    });

    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xlsm'],
        dialogTitle: LunoraLocalization.text('Выберите финансовую книгу Excel'),
      );

      if (files.isEmpty) return;

      final selectedFile = files.first;
      final path = selectedFile.path;
      if (path == null || path.isEmpty) {
        throw Exception('Не удалось получить путь к файлу.');
      }

      if (!mounted) return;
      setState(() {
        _selectedFileName = selectedFile.name;
      });

      final document = await ExcelService.instance.readWorkbook(File(path));
      final isSectionBackup = SectionExcelImportService.instance.isSectionExport(
        sectionKey: 'finance',
        document: document,
      );

      DateTime? budgetPeriod;
      if (!isSectionBackup) {
        final budgetSheet = document.sheets.where((sheet) {
          final name = sheet.name.trim().toLowerCase().replaceAll('ё', 'е');
          return name == 'бюджет';
        }).firstOrNull;

        if (budgetSheet != null && budgetSheet.rows.length > 1) {
          if (!mounted) return;
          budgetPeriod = await showDatePicker(
            context: context,
            initialDate: DateTime.now(),
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
            helpText: LunoraLocalization.text('Выберите месяц бюджета'),
            cancelText: LunoraLocalization.text('Отмена'),
            confirmText: LunoraLocalization.text('Выбрать'),
          );
          if (budgetPeriod == null) return;
          budgetPeriod = DateTime(budgetPeriod.year, budgetPeriod.month);
        }
      }

      if (!mounted) return;
      final result = await Navigator.of(context).push<FinanceExcelImportResult>(
        MaterialPageRoute<FinanceExcelImportResult>(
          builder: (_) => WorkbookImportPreviewPage<FinanceExcelImportResult>(
            document: document,
            title: LunoraLocalization.text('Предпросмотр импорта финансов'),
            onImport: () => isSectionBackup
                ? _importSectionWorkbook(document)
                : FinanceExcelImportService.instance.importWorkbook(
                    document,
                    budgetPeriod: budgetPeriod,
                  ),
          ),
        ),
      );
      if (!mounted || result == null) return;
      Navigator.of(context).pop<FinanceExcelImportResult>(result);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(LunoraLocalization.text('Ошибка импорта: $error')),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isImporting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(LunoraLocalization.text('Импорт финансов'))),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.table_view_rounded,
                  size: 64,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 20),
                Text(
                  LunoraLocalization.text('Импорт из Excel'),
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  '${LunoraLocalization.text('Выберите финансовую книгу Excel. ')}Lunora обработает счета, операции, кредиты, бюджеты и накопления.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                if (_selectedFileName != null) ...[
                  Text(
                    LunoraLocalization.text('Выбран файл:'),
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _selectedFileName!,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 20),
                ],
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _isImporting ? null : _selectAndImport,
                    icon: _isImporting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.file_open_rounded),
                    label: Text(
                      _isImporting
                          ? 'Импорт выполняется...'
                          : 'Выбрать Excel-файл',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  LunoraLocalization.text('Поддерживаются файлы .xlsx и .xlsm'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
