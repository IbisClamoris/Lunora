import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/cloud/lunora_auth_service.dart';
import '../../core/cloud/lunora_cloud_service.dart';
import '../../core/settings/settings_service.dart';
import '../../core/settings/app_settings.dart';

class CloudSyncPage extends StatefulWidget {
  const CloudSyncPage({super.key});

  @override
  State<CloudSyncPage> createState() => _CloudSyncPageState();
}

class _CloudSyncPageState extends State<CloudSyncPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _isRegister = false;
  bool _busy = false;
  String? _message;
  StreamSubscription? _authSubscription;

  bool get _english =>
      SettingsService.instance.settings.language == AppLanguage.english;

  @override
  void initState() {
    super.initState();
    _authSubscription =
        LunoraAuthService.instance.authChanges.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
      if (mounted) setState(() => _message = success);
    } catch (error) {
      if (mounted) setState(() => _message = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = LunoraAuthService.instance;
    final user = auth.currentUser;
    final english = _english;

    return Scaffold(
      appBar: AppBar(
        title: Text(english ? 'Lunora Cloud' : 'Lunora Cloud'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.all(24),
            shrinkWrap: true,
            children: [
              const Icon(Icons.cloud_sync_outlined, size: 52),
              const SizedBox(height: 16),
              Text(
                english
                    ? 'One account for all your devices'
                    : 'Один аккаунт для всех устройств',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                english
                    ? 'Your data stays on this device until sync is enabled. Signing in does not replace your local database.'
                    : 'Данные пока остаются на этом устройстве. Вход в аккаунт сам по себе не заменяет и не удаляет локальную базу.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              if (user != null) ...[
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.account_circle_outlined),
                    title: Text(user.email ?? (english ? 'Signed in' : 'Вход выполнен')),
                    subtitle: Text(english ? 'Lunora Cloud account' : 'Аккаунт Lunora Cloud'),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _run(auth.signOut, english ? 'Signed out.' : 'Вы вышли из аккаунта.'),
                  icon: const Icon(Icons.logout),
                  label: Text(english ? 'Sign out' : 'Выйти'),
                ),
                const SizedBox(height: 8),
                Text(
                  english
                      ? 'Cloud data transfer will be enabled after the sync engine and database migration are installed.'
                      : 'Передача данных включится после установки механизма синхронизации и миграции облачной базы.',
                  textAlign: TextAlign.center,
                ),
              ] else ...[
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(value: false, label: Text(english ? 'Sign in' : 'Войти')),
                    ButtonSegment(value: true, label: Text(english ? 'Create account' : 'Создать аккаунт')),
                  ],
                  selected: {_isRegister},
                  onSelectionChanged: _busy
                      ? null
                      : (value) => setState(() => _isRegister = value.first),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: InputDecoration(
                    labelText: english ? 'Email' : 'Электронная почта',
                    prefixIcon: const Icon(Icons.email_outlined),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _password,
                  obscureText: true,
                  autofillHints: _isRegister
                      ? const [AutofillHints.newPassword]
                      : const [AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: english ? 'Password' : 'Пароль',
                    prefixIcon: const Icon(Icons.lock_outline),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy
                      ? null
                      : () {
                          final email = _email.text.trim();
                          final password = _password.text;
                          if (email.isEmpty || password.length < 6) {
                            setState(() => _message = english
                                ? 'Enter an email and a password of at least 6 characters.'
                                : 'Укажи почту и пароль не короче 6 символов.');
                            return;
                          }
                          _run(
                            () => _isRegister
                                ? auth.signUp(email: email, password: password)
                                : auth.signIn(email: email, password: password),
                            _isRegister
                                ? (english
                                    ? 'Account request sent. Check your email if confirmation is enabled.'
                                    : 'Запрос на регистрацию отправлен. Проверь почту, если подтверждение включено.')
                                : (english ? 'Signed in.' : 'Вход выполнен.'),
                          );
                        },
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_isRegister
                          ? (english ? 'Create account' : 'Создать аккаунт')
                          : (english ? 'Sign in' : 'Войти')),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () {
                          if (_email.text.trim().isEmpty) {
                            setState(() => _message = english
                                ? 'Enter your email first.'
                                : 'Сначала введи адрес электронной почты.');
                            return;
                          }
                          _run(
                            () => auth.resetPassword(_email.text),
                            english
                                ? 'Password reset email requested.'
                                : 'Запрос на сброс пароля отправлен.',
                          );
                        },
                  child: Text(english ? 'Forgot password?' : 'Забыли пароль?'),
                ),
              ],
              if (_message != null) ...[
                const SizedBox(height: 12),
                SelectableText(_message!, textAlign: TextAlign.center),
              ],
              if (!LunoraCloudService.instance.isInitialized) ...[
                const SizedBox(height: 12),
                Text(
                  english
                      ? 'Cloud client is not initialized yet. Check your internet connection and restart the app.'
                      : 'Облачный клиент ещё не запущен. Проверь интернет и перезапусти приложение.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
