import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/settings/settings_service.dart';
import 'core/settings/app_settings.dart';
import 'core/theme/app_theme.dart';
import 'app/shell/lunora_android_home.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ru_RU', null);
  await initializeDateFormatting('en_US', null);
  runApp(const LunoraAndroidApp());

  // Settings and SQLite are deliberately loaded after the first frame.
  // A slow legacy migration must never prevent the mobile shell from rendering.
  unawaited(SettingsService.instance.load().timeout(const Duration(seconds: 30)).catchError((error) {
    debugPrint('Android settings load deferred: $error');
  }));
}

class LunoraAndroidApp extends StatelessWidget {
  const LunoraAndroidApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: SettingsService.instance,
      builder: (context, _) {
        final settings = SettingsService.instance.settings;
        return MaterialApp(
          title: 'Lunora',
          debugShowCheckedModeBanner: false,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            FlutterQuillLocalizations.delegate,
          ],
          supportedLocales: const [Locale('ru', 'RU'), Locale('en', 'US')],
          theme: AppTheme.light(colorTheme: settings.colorTheme, density: settings.density),
          darkTheme: AppTheme.dark(colorTheme: settings.colorTheme, density: settings.density),
          themeMode: switch (settings.themeMode) {
            AppThemeMode.light => ThemeMode.light,
            AppThemeMode.dark => ThemeMode.dark,
            AppThemeMode.system => ThemeMode.system,
          },
          home: const LunoraAndroidHome(),
        );
      },
    );
  }
}
