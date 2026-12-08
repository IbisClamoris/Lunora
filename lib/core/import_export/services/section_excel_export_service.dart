import 'package:lunora/core/database/database.dart';
import 'package:lunora/core/import_export/models/export_document.dart';
import 'package:lunora/core/import_export/models/spreadsheet_document.dart';
import 'package:lunora/core/import_export/services/export_preparation_service.dart';

/// Builds a section-scoped workbook from the section's own database records.
/// Each database table becomes a separate sheet so related records remain
/// distinguishable and can be inspected without flattening relationships.
class SectionExcelExportService {
  SectionExcelExportService._();

  static final SectionExcelExportService instance =
      SectionExcelExportService._();

  static const Map<String, List<String>> _sectionTables = {
    'books': ['book_entries'],
    'diary': ['diary_entries'],
    'planner': ['planner_goals', 'tasks', 'notes'],
    'study': ['study_subjects', 'study_periods', 'study_items'],
    'finance': [
      'finance_accounts',
      'finance_categories',
      'finance_debts',
      'finance_transactions',
      'finance_debt_payments',
      'finance_budgets',
      'finance_budget_templates',
      'finance_savings_goals',
    ],
    // Attachments are external files, not workbook data. Their metadata alone
    // cannot restore the referenced files, so they remain in cloud backups.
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

  static const Map<String, String> _sectionTitles = {
    'books': 'Книги',
    'diary': 'Дневник',
    'planner': 'Мой планер',
    'study': 'Учебный планер',
    'finance': 'Финансы',
    'knowledge': 'База знаний',
    'movies': 'Фильмы и сериалы',
    'recipes': 'Рецепты',
    'wishlist': 'Список желаний',
    'habits': 'Привычки',
    'collections': 'Коллекции',
  };

  static const Map<String, String> _sheetNames = {
    'book_entries': 'Книги',
    'diary_entries': 'Записи дневника',
    'planner_goals': 'Цели',
    'tasks': 'Задачи',
    'study_subjects': 'Предметы',
    'study_periods': 'Учебные периоды',
    'study_items': 'События и задания',
    'finance_accounts': 'Счета',
    'finance_categories': 'Категории',
    'finance_transactions': 'Операции',
    'finance_debts': 'Кредиты',
    'finance_debt_payments': 'Платежи по кредитам',
    'finance_budgets': 'Бюджеты',
    'finance_budget_templates': 'Шаблоны бюджетов',
    'finance_savings_goals': 'Накопления',
    'knowledge_entries': 'Записи',
    'knowledge_links': 'Ссылки',
    
    'movie_entries': 'Коллекция',
    'movie_episodes': 'Сезоны и серии',
    'movie_watch_history': 'Дневник просмотра',
    'movie_genres': 'Жанры',
    'recipe_entries': 'Рецепты',
    'recipe_ingredients': 'Ингредиенты',
    'recipe_steps': 'Шаги приготовления',
    'recipe_meal_plan_entries': 'План питания',
    'wishlist_entries': 'Желания',
    'habits': 'Привычки',
    'habit_completions': 'Отметки выполнения',
    'collections': 'Коллекции',
    'collection_items': 'Элементы коллекций',
    'record_links': 'Связи записей',
  };

  Future<ExportDocument> prepare(String sectionKey) async {
    final key = sectionKey.trim().toLowerCase();
    final tables = _sectionTables[key];
    if (tables == null) {
      throw FormatException('Экспорт Excel не поддерживается для раздела "$sectionKey".');
    }

    final database = await LunoraDatabase.instance.database;
    final sheets = <SpreadsheetSheetData>[];

    for (final table in tables) {
      final columns = await database.rawQuery('PRAGMA table_info($table)');
      if (columns.isEmpty) continue;

      final fieldNames = columns
          .map((column) => column['name']?.toString() ?? '')
          .where((name) => name.isNotEmpty)
          .where((name) => !name.endsWith('_path') &&
              name != 'file_path' &&
              name != 'stored_name')
          .toList();
      if (fieldNames.isEmpty) continue;

      final records = table == 'notes'
          ? await database.query(table, where: 'source_module = ?', whereArgs: ['planner'])
          : await database.query(table);
      final rows = <List<Object?>>[
        fieldNames.map((field) => _headerLabel(field)).toList(),
        for (final record in records)
          fieldNames.map((field) {
            if (table == 'tasks' && field == 'due_time_minutes') {
              return _formatTaskTime(record[field]);
            }
            return _excelValue(record[field]);
          }).toList(),
      ];

      sheets.add(
        SpreadsheetSheetData(
          name: _sheetNames[table] ?? _headerLabel(table),
          rows: rows,
        ),
      );
    }

    if (sheets.isEmpty) {
      throw FormatException('В разделе "$sectionKey" пока нет данных для экспорта.');
    }

    final title = _sectionTitles[key] ?? sectionKey;
    final safeName = title.replaceAll(RegExp(r'[^A-Za-zА-Яа-я0-9_-]+'), '_');
    return ExportPreparationService.instance.prepare(
      sourceModule: title,
      fileName: 'Lunora_$safeName',
      sheets: sheets,
    );
  }

  String _headerLabel(String value) {
    if (value == 'due_time_minutes') return 'Время';
    if (value == 'description') return 'Описание';
    final spaced = value
        .replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'), (match) => '${match[1]} ${match[2]}')
        .replaceAll('_', ' ')
        .trim();
    if (spaced.isEmpty) return value;
    return spaced[0].toUpperCase() + spaced.substring(1);
  }

  Object? _formatTaskTime(Object? value) {
    if (value == null) return 'Весь день';
    final minutes = value is int ? value : int.tryParse(value.toString());
    if (minutes == null) return value;
    final hour = minutes ~/ 60;
    final minute = minutes % 60;
    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
  }

  Object? _excelValue(Object? value) {
    if (value is DateTime) return value.toIso8601String();
    if (value is bool) return value ? 'Да' : 'Нет';
    if (value is List<int>) return value.join(',');
    return value;
  }
}
