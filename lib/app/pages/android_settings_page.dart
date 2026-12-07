import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/settings/app_settings.dart';
import '../../core/localization/lunora_localization.dart';
import '../../core/settings/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/platform/android_update_service.dart';
import 'backup_management_page.dart';
import 'cloud_sync_page.dart';
import '../config/menu_entries.dart';
import '../../core/navigation/lunora_navigation.dart';

class AndroidSettingsPage extends StatefulWidget {
  const AndroidSettingsPage({super.key});

  @override
  State<AndroidSettingsPage> createState() => _AndroidSettingsPageState();
}

class _AndroidSettingsPageState extends State<AndroidSettingsPage> {
  final _service = SettingsService.instance;
  PackageInfo? _packageInfo;
  bool _checking = false;
  bool _installing = false;
  int _received = 0;
  int? _total;

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((value) {
      if (mounted) setState(() => _packageInfo = value);
    });
  }

  Future<void> _checkForUpdates() async {
    if (_checking || _installing) return;
    setState(() => _checking = true);
    final english = _service.settings.language == AppLanguage.english;
    try {
      final update = await AndroidUpdateService.instance.checkForUpdate();
      if (!mounted) return;
      if (update == null) {
        _message(english
            ? 'You are using the latest version.'
            : 'Установлена последняя версия Lunora.');
        return;
      }

      final install = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(english ? 'Update available' : 'Доступно обновление'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(english
                    ? 'Lunora ${update.version} is available. A backup will be created before installation.'
                    : 'Доступна Lunora ${update.version}. Перед установкой будет создана резервная копия данных.'),
                if (update.notes.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(english ? 'What’s new' : 'Что нового',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(update.notes),
                ],
                const SizedBox(height: 12),
                Text(
                  english
                      ? 'Android will ask you to confirm the installation.'
                      : 'Android попросит подтвердить установку.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(english ? 'Later' : 'Позже'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(english ? 'Download and install' : 'Скачать и установить'),
            ),
          ],
        ),
      );
      if (install != true || !mounted) return;

      setState(() {
        _checking = false;
        _installing = true;
        _received = 0;
        _total = null;
      });
      await AndroidUpdateService.instance.downloadVerifyBackupAndInstall(
        update,
        onProgress: (received, total) {
          if (mounted) setState(() {
            _received = received;
            _total = total;
          });
        },
      );
      if (mounted) {
        _message(english
            ? 'The Android installer was opened.'
            : 'Открылся системный установщик Android.');
      }
    } catch (error) {
      if (mounted) {
        _message(english
            ? 'Could not update Lunora: $error'
            : 'Не удалось обновить Lunora: $error');
      }
    } finally {
      if (mounted) setState(() {
        _checking = false;
        _installing = false;
      });
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(value)));
  }

  String _currencyLabel(String currency) => switch (currency) {
        'RUB' => '₽ RUB',
        'EUR' => '€ EUR',
        'USD' => '\$ USD',
        'GBP' => '£ GBP',
        _ => currency,
      };

  Future<void> _chooseCurrency() async {
    final current = _service.settings;
    final value = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(LunoraLocalization.text('Валюта', 'Currency'),
                  style: Theme.of(sheetContext).textTheme.titleMedium),
            ),
            for (final currency in ['RUB', 'EUR', 'USD', 'GBP'])
              ListTile(
                title: Text(_currencyLabel(currency)),
                trailing: current.currency == currency
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(sheetContext, currency),
              ),
          ],
        ),
      ),
    );
    if (value == null || !mounted) return;
    await _service.update(_service.settings.copyWith(currency: value));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final settings = _service.settings;
    final palette = Theme.of(context).extension<LunoraPalette>()!;
    final info = _packageInfo;
    final progress = _total != null && _total! > 0
        ? (_received / _total!).clamp(0.0, 1.0)
        : null;

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(LunoraLocalization.text('ВНЕШНИЙ ВИД', 'APPEARANCE'), style: TextStyle(color: palette.secondary, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.3)),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                title: Text(LunoraLocalization.text('Тема оформления', 'Appearance theme')),
                subtitle: Text(switch (settings.themeMode) { AppThemeMode.light => LunoraLocalization.text('Светлая', 'Light'), AppThemeMode.dark => LunoraLocalization.text('Тёмная', 'Dark'), AppThemeMode.system => LunoraLocalization.text('Как в системе', 'System') }),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final value = await showModalBottomSheet<AppThemeMode>(
                    context: context,
                    builder: (context) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: AppThemeMode.values.map((v) => ListTile(title: Text(switch(v) { AppThemeMode.light => LunoraLocalization.text('Светлая', 'Light'), AppThemeMode.dark => LunoraLocalization.text('Тёмная', 'Dark'), AppThemeMode.system => LunoraLocalization.text('Как в системе', 'System') }), onTap: () => Navigator.pop(context, v))).toList())),
                  );
                  if (value != null) {
                    await _service.update(_service.settings.copyWith(themeMode: value));
                    if (mounted) setState(() {});
                  }
                },
              ),
              const Divider(height: 1),
              ListTile(
                title: Text(LunoraLocalization.text('Цветовая палитра', 'Colour palette')),
                subtitle: Text(settings.colorTheme.name),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final value = await showModalBottomSheet<AppColorTheme>(
                    context: context,
                    builder: (context) => SafeArea(child: ListView(shrinkWrap: true, children: AppColorTheme.values.map((v) => ListTile(title: Text(v.name), onTap: () => Navigator.pop(context, v))).toList())),
                  );
                  if (value != null) {
                    await _service.update(_service.settings.copyWith(colorTheme: value));
                    if (mounted) setState(() {});
                  }
                },
              ),
              const Divider(height: 1),
              ListTile(
                title: Text(LunoraLocalization.text('Язык', 'Language')),
                subtitle: Text(settings.language == AppLanguage.russian ? LunoraLocalization.text('Русский', 'Russian') : 'English'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final value = await showModalBottomSheet<AppLanguage>(
                    context: context,
                    builder: (context) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: AppLanguage.values.map((v) => ListTile(title: Text(v == AppLanguage.russian ? LunoraLocalization.text('Русский', 'Russian') : 'English'), onTap: () => Navigator.pop(context, v))).toList())),
                  );
                  if (value != null) {
                    await _service.update(_service.settings.copyWith(language: value));
                    if (mounted) setState(() {});
                  }
                },
              ),
              const Divider(height: 1),
              ListTile(
                title: Text(LunoraLocalization.text('Валюта', 'Currency')),
                subtitle: Text(_currencyLabel(settings.currency)),
                trailing: const Icon(Icons.chevron_right),
                onTap: _chooseCurrency,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(LunoraLocalization.text('РАЗДЕЛЫ МЕНЮ', 'MENU SECTIONS'), style: TextStyle(color: palette.secondary, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.3)),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    LunoraLocalization.text(
                      'Выбери, какие разделы показывать в боковом меню. Настройка сохраняется автоматически.',
                      'Choose which sections appear in the sidebar. Changes are saved automatically.',
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ),
              for (var index = 1; index < menuEntries.length - 1; index++) ...[
                if (index > 1) const Divider(height: 1),
                Builder(builder: (context) {
                  final section = LunoraSection.values[index];
                  final enabled = settings.isSectionEnabled(section.name);
                  final entry = menuEntries[index];
                  return SwitchListTile(
                    secondary: Icon(entry.icon, color: enabled ? palette.accent : palette.secondary),
                    title: Text(LunoraLocalization.text(entry.title)),
                    value: enabled,
                    onChanged: (value) async {
                      await _service.update(_service.settings.setSectionEnabled(section.name, value));
                      if (mounted) setState(() {});
                    },
                  );
                }),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(LunoraLocalization.text('ПРИЛОЖЕНИЕ', 'APP'), style: TextStyle(color: palette.secondary, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.3)),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.phone_android),
                title: Text(LunoraLocalization.text('Lunora для Android', 'Lunora for Android')),
                subtitle: Text(info == null
                    ? LunoraLocalization.text('Версия загружается…', 'Loading version…')
                    : LunoraLocalization.text('Версия ${info.version} · сборка ${info.buildNumber}', 'Version ${info.version} · build ${info.buildNumber}')),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.backup_outlined),
                title: Text(LunoraLocalization.text('Резервные копии', 'Backups')),
                subtitle: Text(LunoraLocalization.text('Создание, импорт и восстановление данных', 'Create, import and restore data')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const BackupManagementPage(),
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.cloud_outlined),
                title: Text(LunoraLocalization.text('Облачные хранилища', 'Cloud storage')),
                subtitle: Text(LunoraLocalization.text(
                  'Подключение аккаунтов и хранение резервных копий',
                  'Connect accounts and store backups',
                )),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const CloudSyncPage(),
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.system_update_alt),
                title: Text(LunoraLocalization.text('Проверить обновления', 'Check for updates')),
                subtitle: Text(LunoraLocalization.text('Обновления из GitHub Releases', 'Updates from GitHub Releases')),
                trailing: _checking || _installing
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.chevron_right),
                onTap: _checking || _installing ? null : _checkForUpdates,
              ),
              if (_installing) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: LinearProgressIndicator(value: progress),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(_total == null
                        ? LunoraLocalization.text('Загрузка обновления…', 'Downloading update…')
                        : LunoraLocalization.text('Загружено ${(_received / 1048576).toStringAsFixed(1)} из ${(_total! / 1048576).toStringAsFixed(1)} МБ', 'Downloaded ${(_received / 1048576).toStringAsFixed(1)} of ${(_total! / 1048576).toStringAsFixed(1)} MB')),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
