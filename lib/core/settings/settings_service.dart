import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../database/database.dart';
import 'app_settings.dart';

class SettingsService extends ChangeNotifier {
  SettingsService._();

  static final SettingsService instance = SettingsService._();

  AppSettings _settings = const AppSettings();

  AppSettings get settings => _settings;

  Future<void> load() async {
    final db = await LunoraDatabase.instance.database;
    LunoraDatabase.instance.onStartupStage?.call('Чтение настроек…');
    LunoraDatabase.instance.onStartupStage?.call('Запрос таблицы настроек к SQLite…');
    final rows = await db
        .query(
          'settings',
          columns: const ['setting_key', 'setting_value'],
          orderBy: 'setting_key',
        )
        .timeout(const Duration(seconds: 12));
    LunoraDatabase.instance.onStartupStage?.call('Получено записей настроек: ${rows.length}. Обработка…');

    final values = <String, String>{};

    for (final row in rows) {
      final key = row['setting_key'] as String;
      final value = row['setting_value'] as String?;

      if (value != null) {
        values[key] = value;
      }
    }

    LunoraDatabase.instance.onStartupStage?.call('Преобразование параметров…');
    _settings = _fromMap(values);
    notifyListeners();
    LunoraDatabase.instance.onStartupStage?.call('Настройки загружены.');
  }

  Future<void> save() async {
    final db = await LunoraDatabase.instance.database;
    final values = _toMap(_settings);

    await db.transaction((txn) async {
      for (final entry in values.entries) {
        await txn.insert('settings', {
          'setting_key': entry.key,
          'setting_value': entry.value,
          'updated_at': DateTime.now().toIso8601String(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<void> update(AppSettings newSettings) async {
    _settings = newSettings;
    await save();
    notifyListeners();
  }

  Future<void> reset() async {
    _settings = const AppSettings();
    await save();
    notifyListeners();
  }

  Map<String, String> _toMap(AppSettings settings) {
    return {
      'themeMode': settings.themeMode.name,
      'language': settings.language.name,
      'density': settings.density.name,
      'colorTheme': settings.colorTheme.name,
      'currency': settings.currency,
      'dateFormat': settings.dateFormat,
      'use24HourTime': settings.use24HourTime.toString(),
      'firstDayMonday': settings.firstDayMonday.toString(),
      'notificationsEnabled': settings.notificationsEnabled.toString(),
      'soundEnabled': settings.soundEnabled.toString(),
      'notificationVolume': settings.notificationVolume.toString(),
      'quietHoursEnabled': settings.quietHoursEnabled.toString(),
      'quietHoursStart': settings.quietHoursStart,
      'quietHoursEnd': settings.quietHoursEnd,
      'reminderLeadTimeMinutes': settings.reminderLeadTimeMinutes.toString(),
      'startWithWindows': settings.startWithWindows.toString(),
      'checkForUpdatesAutomatically': settings.checkForUpdatesAutomatically.toString(),
      'minimizeToTray': settings.minimizeToTray.toString(),
      'botanicalDecorations': settings.botanicalDecorations.toString(),
      'animationsEnabled': settings.animationsEnabled.toString(),
      'sectionVisibility': jsonEncode(settings.sectionVisibility),
      'dashboardWidgetOrder': jsonEncode(settings.dashboardWidgetOrder),
      'dashboardWidgetVisibility': jsonEncode(settings.dashboardWidgetVisibility),
      'dashboardWidgetColumns': jsonEncode(settings.dashboardWidgetColumns),
      'quickActionOrder': jsonEncode(settings.quickActionOrder),
      'quickActionVisibility': jsonEncode(settings.quickActionVisibility),
      'quickActionVisibleCount': settings.quickActionVisibleCount.toString(),
    };
  }

  AppSettings _fromMap(Map<String, String> values) {
    return AppSettings(
      themeMode: AppThemeMode.values.firstWhere(
        (value) => value.name == values['themeMode'],
        orElse: () => AppThemeMode.light,
      ),
      language: AppLanguage.values.firstWhere(
        (value) => value.name == values['language'],
        orElse: () => AppLanguage.russian,
      ),
      density: AppDensity.values.firstWhere(
        (value) => value.name == values['density'],
        orElse: () => AppDensity.comfortable,
      ),
      colorTheme: AppColorTheme.values.firstWhere(
        (value) => value.name == values['colorTheme'],
        orElse: () => AppColorTheme.botanical,
      ),
      currency: values['currency'] ?? 'RUB',
      dateFormat: values['dateFormat'] ?? 'dd.MM.yyyy',
      use24HourTime: _bool(values, 'use24HourTime', true),
      firstDayMonday: _bool(values, 'firstDayMonday', true),
      notificationsEnabled: _bool(values, 'notificationsEnabled', true),
      soundEnabled: _bool(values, 'soundEnabled', true),
      notificationVolume:
          int.tryParse(values['notificationVolume'] ?? '') ?? 70,
      quietHoursEnabled: _bool(values, 'quietHoursEnabled', false),
      quietHoursStart: values['quietHoursStart'] ?? '23:00',
      quietHoursEnd: values['quietHoursEnd'] ?? '08:00',
      reminderLeadTimeMinutes: (int.tryParse(values['reminderLeadTimeMinutes'] ?? '') ?? 15).clamp(5, 60).toInt(),
      startWithWindows: _bool(values, 'startWithWindows', false),
      checkForUpdatesAutomatically: _bool(values, 'checkForUpdatesAutomatically', true),
      minimizeToTray: _bool(values, 'minimizeToTray', true),
      botanicalDecorations: _bool(values, 'botanicalDecorations', true),
      animationsEnabled: _bool(values, 'animationsEnabled', true),
      sectionVisibility: _decodeSectionVisibility(values['sectionVisibility']),
      dashboardWidgetOrder: _decodeDashboardWidgetOrder(values['dashboardWidgetOrder']),
      dashboardWidgetVisibility: _decodeSectionVisibility(values['dashboardWidgetVisibility']),
      dashboardWidgetColumns: _decodeDashboardWidgetColumns(values['dashboardWidgetColumns']),
      quickActionOrder: _decodeQuickActionOrder(values['quickActionOrder']),
      quickActionVisibility: _decodeSectionVisibility(values['quickActionVisibility']),
      quickActionVisibleCount: (int.tryParse(values['quickActionVisibleCount'] ?? '') ?? 4).clamp(4, 13).toInt(),
    );
  }

  List<String> _decodeDashboardWidgetOrder(String? raw) {
    const defaults = [
      'overview', 'agenda', 'inProgress', 'reminders', 'quickActions',
      'thought', 'habits', 'reading', 'movies', 'collections', 'finance',
      'recipes', 'wishlist', 'diary', 'shopping',
    ];
    if (raw == null || raw.isEmpty) return defaults;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final valid = decoded.whereType<String>().where((value) =>
            defaults.contains(value)).toSet().toList();
        for (final value in defaults) {
          if (!valid.contains(value)) valid.add(value);
        }
        return valid;
      }
    } catch (_) {
      return defaults;
    }
    return defaults;
  }

  List<String> _decodeQuickActionOrder(String? raw) {
    const defaults = ['planner', 'diary', 'shopping', 'recipe', 'calendar', 'books', 'movies', 'wishlist', 'habits', 'collections', 'finances', 'knowledgeBase', 'studyPlanner'];
    if (raw == null || raw.isEmpty) return defaults;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final valid = decoded.whereType<String>().where(defaults.contains).toSet().toList();
        for (final id in defaults) {
          if (!valid.contains(id)) valid.add(id);
        }
        return valid;
      }
    } catch (_) {
      return defaults;
    }
    return defaults;
  }

  Map<String, int> _decodeDashboardWidgetColumns(String? raw) {
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded.map((key, value) {
          final column = value is num ? value.toInt() : int.tryParse('$value') ?? 0;
          return MapEntry(key, column.clamp(0, 1).toInt());
        });
      }
    } catch (_) {
      return const {};
    }
    return const {};
  }

  Map<String, bool> _decodeSectionVisibility(String? raw) {
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded.map((key, value) => MapEntry(key, value == true));
      }
    } catch (_) {
      return const {};
    }
    return const {};
  }

  bool _bool(Map<String, String> values, String key, bool defaultValue) {
    return values[key] == null ? defaultValue : values[key] == 'true';
  }
}
