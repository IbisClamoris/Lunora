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
    'books': ['book_entries'],
    'diary': ['diary_entries'],
    'planner': ['planner_goals', 'tasks', 'notes'],
    'study': ['study_subjects', 'study_periods', 'study_items'],
    'finance': [
      'finance_accounts',
      'finance_categories',
      'finance_transactions',
      'finance_debts',
      'finance_debt_payments',
      'finance_budgets',
      'finance_budget_templates',
      'finance_savings_goals',
    ],
    // Attachments are files stored outside SQLite. Excel cannot restore their
    // binary content or valid local paths; cloud backup handles those assets.
    'knowledge': ['knowledge_entries', 'knowledge_links'],
    'movies': ['movie_entries', 'movie_episodes', 'movie_watch_history', 'movie_genres'],
    'recipes': [
      'recipe_entries',
      'recipe_ingredients',
      'recipe_steps',
      'recipe_meal_plan_entries',
    ],
    'wishlist': ['wishlist_entries'],
    'habits': ['habits', 'habit_completions'],
    'collections': ['collections', 'collection_items', 'record_links'],
  };

  static const Map<String, String> _sheetTables = {
    'Книги': 'book_entries',
    'Записи дневника': 'diary_entries',
    'Цели': 'planner_goals',
    'Задачи': 'tasks',
    'Заметки': 'notes',
    'Предметы': 'study_subjects',
    'Учебные периоды': 'study_periods',
    'События и задания': 'study_items',
    'Счета': 'finance_accounts',
    'Категории': 'finance_categories',
    'Операции': 'finance_transactions',
    'Кредиты': 'finance_debts',
    'Платежи по кредитам': 'finance_debt_payments',
    'Бюджеты': 'finance_budgets',
    'Шаблоны бюджетов': 'finance_budget_templates',
    'Накопления': 'finance_savings_goals',
    'Записи': 'knowledge_entries',
    'Ссылки': 'knowledge_links',
    'Коллекция': 'movie_entries',
    'Сезоны и серии': 'movie_episodes',
    'Дневник просмотра': 'movie_watch_history',
    'Жанры': 'movie_genres',
    'Рецепты': 'recipe_entries',
    'Ингредиенты': 'recipe_ingredients',
    'Шаги приготовления': 'recipe_steps',
    'План питания': 'recipe_meal_plan_entries',
    'Желания': 'wishlist_entries',
    'Привычки': 'habits',
    'Отметки выполнения': 'habit_completions',
    'Коллекции': 'collections',
    'Элементы коллекций': 'collection_items',
    'Связи записей': 'record_links',
  };

  bool isSectionExport({
    required String sectionKey,
    required SpreadsheetDocument document,
  }) {
    final tables = _sectionTables[sectionKey.trim().toLowerCase()];
    if (tables == null) return false;
    return document.sheets.any((sheet) {
      final table = _sheetTables[sheet.name.trim()];
      if (table == null || !tables.contains(table) || sheet.rows.isEmpty) {
        return false;
      }
      final headers = sheet.rows.first
          .map((cell) => cell?.toString().trim().toLowerCase() ?? '')
          .toSet();
      return headers.contains('title') || headers.contains('name');
    });
  }

  Future<ImportResult> importWorkbook({
    required String sectionKey,
    required SpreadsheetDocument document,
  }) async {
    final tables = _sectionTables[sectionKey.trim().toLowerCase()];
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

          final schema = await transaction.rawQuery('PRAGMA table_info($table)');
          final allowedColumns = schema
              .map((column) => column['name']?.toString() ?? '')
              .where((name) => name.isNotEmpty)
              .toSet();

          // Resolve human-readable Excel headers against the actual SQLite
          // schema using the exact same formatter as the exporter. This avoids
          // lossy reverse conversion and keeps the allow-list authoritative.
          final headerToColumn = <String, String>{};
          for (final column in allowedColumns) {
            final key = _headerKey(_headerLabel(column));
            if (headerToColumn.containsKey(key)) {
              throw FormatException(
                'Неоднозначное имя столбца в таблице «$table».',
              );
            }
            headerToColumn[key] = column;
          }

          final headers = sheet.rows.first
              .map((value) => value?.toString().trim() ?? '')
              .toList();
          final columns = headers.map((header) {
            return headerToColumn[_headerKey(header)];
          }).toList();

          if (columns.any((column) => column == null) ||
              columns.toSet().length != columns.length) {
            throw FormatException(
              'Структура листа «${sheet.name}» не соответствует формату экспорта Lunora.',
            );
          }

          for (final cells in sheet.rows.skip(1)) {
            final row = <String, Object?>{};
            for (var index = 0; index < columns.length; index++) {
              final column = columns[index]!;
              row[column] = index < cells.length ? cells[index] : null;
            }

            if (row.values.every(
              (value) => value == null || value.toString().trim().isEmpty,
            )) {
              skippedCount++;
              continue;
            }

            if (table == 'notes') row['source_module'] = 'planner';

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

  String _headerLabel(String value) {
    final spaced = value
        .replaceAllMapped(
          RegExp(r'([a-z0-9])([A-Z])'),
          (match) => '${match[1]} ${match[2]}',
        )
        .replaceAll('_', ' ')
        .trim();
    if (spaced.isEmpty) return value;
    return spaced[0].toUpperCase() + spaced.substring(1);
  }

  String _headerKey(String value) => value.trim().toLowerCase();
}
