import 'package:flutter/material.dart';
import '../../core/settings/app_settings.dart';
import '../../core/settings/settings_service.dart';
import '../../core/theme/app_theme.dart';

class AndroidSettingsPage extends StatelessWidget {
  const AndroidSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final service = SettingsService.instance;
    final settings = service.settings;
    final palette = Theme.of(context).extension<LunoraPalette>()!;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text('ВНЕШНИЙ ВИД', style: TextStyle(color: palette.secondary, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.3)),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                title: const Text('Тема оформления'),
                subtitle: Text(switch (settings.themeMode) { AppThemeMode.light => 'Светлая', AppThemeMode.dark => 'Тёмная', AppThemeMode.system => 'Как в системе' }),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final value = await showModalBottomSheet<AppThemeMode>(
                    context: context,
                    builder: (context) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: AppThemeMode.values.map((v) => ListTile(title: Text(switch(v) { AppThemeMode.light => 'Светлая', AppThemeMode.dark => 'Тёмная', AppThemeMode.system => 'Как в системе' }), onTap: () => Navigator.pop(context, v))).toList())),
                  );
                  if (value != null) await service.update(settings.copyWith(themeMode: value));
                },
              ),
              const Divider(height: 1),
              ListTile(
                title: const Text('Цветовая палитра'),
                subtitle: Text(settings.colorTheme.name),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final value = await showModalBottomSheet<AppColorTheme>(
                    context: context,
                    builder: (context) => SafeArea(child: ListView(shrinkWrap: true, children: AppColorTheme.values.map((v) => ListTile(title: Text(v.name), onTap: () => Navigator.pop(context, v))).toList())),
                  );
                  if (value != null) await service.update(settings.copyWith(colorTheme: value));
                },
              ),
              const Divider(height: 1),
              ListTile(
                title: const Text('Язык'),
                subtitle: Text(settings.language == AppLanguage.russian ? 'Русский' : 'English'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final value = await showModalBottomSheet<AppLanguage>(
                    context: context,
                    builder: (context) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: AppLanguage.values.map((v) => ListTile(title: Text(v == AppLanguage.russian ? 'Русский' : 'English'), onTap: () => Navigator.pop(context, v))).toList())),
                  );
                  if (value != null) await service.update(settings.copyWith(language: value));
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text('ПРИЛОЖЕНИЕ', style: TextStyle(color: palette.secondary, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.3)),
        const SizedBox(height: 12),
        const Card(child: ListTile(leading: Icon(Icons.phone_android), title: Text('Lunora для Android'), subtitle: Text('Мобильная версия без функций Windows'))),
      ],
    );
  }
}
