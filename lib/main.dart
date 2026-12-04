import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' show Intl;
import 'package:window_manager/window_manager.dart';

import 'app/shell/lunora_home.dart';
import 'features/notifications/services/notification_scheduler.dart';
import 'features/notifications/services/system_notification_service.dart';
import 'core/settings/settings_service.dart';
import 'core/database/database.dart';
import 'core/settings/app_settings.dart';
import 'core/theme/app_theme.dart';
import 'core/platform/lunora_tray_service.dart';
import 'core/cloud/lunora_cloud_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  _installStartupDiagnostics();

  // Render the Flutter application before touching SQLite or native plugins.
  runApp(const LunoraApp());

  WidgetsBinding.instance.addPostFrameCallback((_) {
    _configureDesktopWindow();
  });
}

void _installStartupDiagnostics() {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('LUNORA FLUTTER ERROR: ${details.exceptionAsString()}');
    if (details.stack != null) {
      debugPrintStack(stackTrace: details.stack);
    }
  };

  ErrorWidget.builder = (details) {
    final message = details.exceptionAsString();
    debugPrint('LUNORA WIDGET BUILD ERROR: $message');
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: const Color(0xFFF1EDF7),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.bug_report_outlined, size: 36, color: Color(0xFF704A91)),
                    const SizedBox(height: 16),
                    const Text(
                      'Lunora: ошибка отображения',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Color(0xFF292044)),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Приложение не смогло построить этот экран. Текст ошибки поможет определить причину.',
                      style: TextStyle(color: Color(0xFF292044)),
                    ),
                    const SizedBox(height: 12),
                    SelectableText(
                      message,
                      style: const TextStyle(fontSize: 13, color: Color(0xFF292044)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  };
}

void _configureDesktopWindow() {
  if (!Platform.isWindows) return;

  try {
    final window = WindowManager.instance.getCurrent();
    if (window != null) {
      window.titleBarStyle = TitleBarStyle.hidden;
    }
  } catch (error, stackTrace) {
    debugPrint('Не удалось настроить окно Lunora: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
}

extension LunoraThemeContext on BuildContext {
  LunoraPalette get palette =>
      Theme.of(this).extension<LunoraPalette>()!;
}

class LunoraApp extends StatelessWidget {
  const LunoraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: SettingsService.instance,
      builder: (context, child) {
        final settings = SettingsService.instance.settings;

        Intl.defaultLocale =
            settings.language == AppLanguage.english ? 'en_US' : 'ru_RU';

        final lightTheme = AppTheme.light(
          colorTheme: settings.colorTheme,
          density: settings.density,
        );

        final darkTheme = AppTheme.dark(
          colorTheme: settings.colorTheme,
          density: settings.density,
        );

        return MaterialApp(
          title: 'Lunora',
          debugShowCheckedModeBanner: false,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            FlutterQuillLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('ru', 'RU'),
            Locale('en', 'US'),
          ],
          locale: settings.language == AppLanguage.english
              ? const Locale('en', 'US')
              : const Locale('ru', 'RU'),
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: switch (settings.themeMode) {
            AppThemeMode.light => ThemeMode.light,
            AppThemeMode.dark => ThemeMode.dark,
            AppThemeMode.system => ThemeMode.system,
          },
          home: const _StartupGate(),
        );
      },
    );
  }
}

class _StartupGate extends StatefulWidget {
  const _StartupGate();

  @override
  State<_StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<_StartupGate> {
  Object? _startupError;
  bool _isLoading = true;
  String _startupStage = 'Подготовка…';

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _startupError = null;
        _startupStage = 'Подготовка…';
      });
    }

    try {
      _setStartupStage('Загрузка локализации…');
      await initializeDateFormatting('ru', null).timeout(const Duration(seconds: 20));
      await initializeDateFormatting('ru_RU', null).timeout(const Duration(seconds: 20));
      await initializeDateFormatting('en_US', null).timeout(const Duration(seconds: 20));

      _setStartupStage('Открытие базы данных и настроек…');
      LunoraDatabase.instance.onStartupStage = _setStartupStage;
      await SettingsService.instance.load().timeout(const Duration(seconds: 25));
      // Cloud startup is deliberately non-blocking: local SQLite remains available offline.
      unawaited(LunoraCloudService.instance.initialize());

      if (!mounted) return;
      setState(() => _isLoading = false);

      _setStartupStage('Готово');
      _initializeNotifications();
      _initializeTray();
    } catch (error, stackTrace) {
      debugPrint('Ошибка запуска Lunora: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      setState(() {
        _startupError = '$_startupStage\n$error';
        _isLoading = false;
      });
    }
  }

  void _setStartupStage(String stage) {
    debugPrint('LUNORA STARTUP STAGE: $stage');
    if (mounted) setState(() => _startupStage = stage);
  }

  Future<void> _initializeNotifications() async {
    try {
      await SystemNotificationService.instance.initialize();
      await NotificationScheduler.instance.start();
    } catch (error, stackTrace) {
      debugPrint('Ошибка запуска уведомлений Lunora: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> _initializeTray() async {
    if (!Platform.isWindows) return;
    try {
      await LunoraTrayService.instance.initialize();
    } catch (error, stackTrace) {
      debugPrint('Ошибка запуска системного трея Lunora: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLoading && _startupError == null) {
      return const LunoraHome();
    }

    final isEnglish =
        SettingsService.instance.settings.language == AppLanguage.english;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: _isLoading
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.nightlight_round, size: 42),
                        const SizedBox(height: 22),
                        const CircularProgressIndicator(),
                        const SizedBox(height: 18),
                        Text(
                          isEnglish ? 'Preparing your space…' : 'Подготавливаем Lunora…\n$_startupStage',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.warning_amber_rounded, size: 42),
                        const SizedBox(height: 16),
                        Text(
                          isEnglish
                              ? 'Lunora could not finish starting'
                              : 'Не удалось запустить Lunora',
                          style: Theme.of(context).textTheme.titleLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        SelectableText('$_startupError', textAlign: TextAlign.center),
                        const SizedBox(height: 22),
                        FilledButton.icon(
                          onPressed: _initialize,
                          icon: const Icon(Icons.refresh),
                          label: Text(isEnglish ? 'Retry' : 'Повторить'),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
