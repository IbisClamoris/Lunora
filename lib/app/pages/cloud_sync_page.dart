import 'package:flutter/material.dart';
import '../../core/localization/lunora_localization.dart';

/// Cloud account management screen. Provider adapters are added independently;
/// this page intentionally does not simulate successful connections.
class CloudSyncPage extends StatelessWidget {
  const CloudSyncPage({super.key});

  static const _providers = <({String name, IconData icon, String note})>[
    (name: 'Google Drive', icon: Icons.cloud_outlined, note: 'Google account authorization'),
    (name: 'Dropbox', icon: Icons.cloud_circle_outlined, note: 'Dropbox account authorization'),
    (name: 'Microsoft OneDrive', icon: Icons.cloud_queue_outlined, note: 'Microsoft account authorization'),
    (name: 'MEGA', icon: Icons.shield_outlined, note: 'MEGA API compatibility validation'),
  ];

  @override
  Widget build(BuildContext context) {
    final english = Localizations.localeOf(context).languageCode == 'en';

    return Scaffold(
      appBar: AppBar(
        title: Text(english ? 'Cloud accounts' : 'Облачные аккаунты'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Icon(Icons.cloud_done_outlined,
                  size: 52, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 16),
              Text(
                english ? 'Your clouds, your choice' : 'Твои облака, твой выбор',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                english
                    ? 'Connect one or more accounts from each provider. Lunora will use them only to store and restore encrypted backup archives. No Lunora cloud account is required.'
                    : 'Можно подключить несколько аккаунтов каждого сервиса. Lunora будет использовать их только для сохранения и восстановления зашифрованных резервных копий. Аккаунт Lunora не понадобится.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              for (final provider in _providers)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 8,
                    ),
                    leading: Icon(provider.icon, size: 30),
                    title: Text(provider.name),
                    subtitle: Text(
                      english
                          ? 'Connection setup is being prepared'
                          : 'Подключение готовится',
                    ),
                    trailing: const Icon(Icons.hourglass_top_rounded),
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                english
                    ? 'Cloud connections will become available after each provider’s secure sign-in flow and backup transfer are tested on Windows and Android.'
                    : 'Подключение появится после того, как авторизация и передача резервных копий для каждого сервиса будут проверены на Windows и Android.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
