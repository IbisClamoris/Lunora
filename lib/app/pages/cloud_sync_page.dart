import 'dart:io';

import 'package:flutter/material.dart';
import '../../shared/widgets/lunora_theme_decoration.dart';

import '../../core/cloud_storage/cloud_storage_provider.dart';
import '../../core/cloud_storage/google_drive_provider.dart';
import '../../core/cloud_storage/dropbox_provider.dart';
import '../../core/services/lunora_backup_archive_service.dart';
import '../../core/services/restore_service.dart';

/// Cloud backup management for the supported Google Drive and Dropbox providers.
class CloudSyncPage extends StatefulWidget {
  const CloudSyncPage({super.key});

  @override
  State<CloudSyncPage> createState() => _CloudSyncPageState();
}

class _CloudSyncPageState extends State<CloudSyncPage> {
  final GoogleDriveProvider _googleDrive = GoogleDriveProvider();
  final DropboxProvider _dropbox = DropboxProvider();
  CloudStorageAccount? _dropboxAccount;
  List<CloudBackupFile> _dropboxBackups = const [];
  CloudStorageAccount? _account;
  List<CloudBackupFile> _backups = const [];
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _restoreSavedConnection();
    _restoreDropboxConnection();
  }

  Future<void> _restoreSavedConnection() async {
    if (mounted) setState(() => _working = true);
    try {
      final account = await _googleDrive.restoreSession();
      if (account == null || !mounted) return;
      setState(() => _account = account);
      try {
        final backups = await _googleDrive.listBackups(account);
        if (mounted) setState(() => _backups = backups);
      } catch (error) {
        if (mounted) {
          _message(_text(
            'Google Drive подключён, но список копий не загрузился: ${_friendlyError(error)}',
            'Google Drive connected, but backups could not be loaded: ${_friendlyError(error)}',
          ));
        }
      }
    } catch (error) {
      if (mounted) {
        _message(_text(
          'Не удалось восстановить подключение Google Drive. Подключи аккаунт повторно: ${_friendlyError(error)}',
          'Could not restore Google Drive connection. Please reconnect: ${_friendlyError(error)}',
        ));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  bool get _english =>
      Localizations.localeOf(context).languageCode == 'en';

  String _text(String ru, String en) => _english ? en : ru;

  Future<void> _connectGoogleDrive() async {
    setState(() => _working = true);
    try {
      // Authentication and backup discovery are separate operations. Keep the
      // account connected even if listing existing backups temporarily fails.
      final account = await _googleDrive.authorize();
      if (!mounted) return;
      setState(() {
        _account = account;
        _backups = const [];
      });
      _message(_text(
        'Google Drive подключён: ${account.displayName}',
        'Google Drive connected: ${account.displayName}',
      ));

      try {
        final backups = await _googleDrive.listBackups(account);
        if (mounted) setState(() => _backups = backups);
      } catch (error) {
        if (mounted) {
          _message(_text(
            'Аккаунт подключён, но список копий пока не загрузился: ${_friendlyError(error)}',
            'Account connected, but backups could not be loaded: ${_friendlyError(error)}',
          ));
        }
      }
    } catch (error) {
      if (mounted) _message(_friendlyError(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _restoreDropboxConnection() async {
    try {
      final account = await _dropbox.restoreSavedSession();
      if (account == null || !mounted) return;
      setState(() => _dropboxAccount = account);
      final backups = await _dropbox.listBackups(account);
      if (mounted) setState(() => _dropboxBackups = backups);
    } catch (error) {
      if (mounted) _message(_text(
        'Не удалось восстановить Dropbox: ${_friendlyError(error)}',
        'Could not restore Dropbox: ${_friendlyError(error)}',
      ));
    }
  }

  Future<void> _connectDropbox() async {
    setState(() => _working = true);
    try {
      final account = await _dropbox.authorize();
      if (!mounted) return;
      setState(() => _dropboxAccount = account);
      final backups = await _dropbox.listBackups(account);
      if (mounted) {
        setState(() => _dropboxBackups = backups);
        _message(_text(
          'Dropbox подключён: ${account.displayName}',
          'Dropbox connected: ${account.displayName}',
        ));
      }
    } catch (error) {
      if (mounted) _message(_friendlyError(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _createDropboxBackup() async {
    final account = _dropboxAccount;
    if (account == null) return;
    final password = await _askPassword(create: true);
    if (password == null) return;
    setState(() => _working = true);
    try {
      final archive = await LunoraBackupArchiveService.instance.createArchive(
        password: password,
      );
      final name = archive.uri.pathSegments.last;
      await _dropbox.uploadBackup(
        account: account,
        localFilePath: archive.path,
        fileName: name,
      );
      final backups = await _dropbox.listBackups(account);
      if (mounted) {
        setState(() => _dropboxBackups = backups);
        _message(_text(
          'Зашифрованная копия загружена в Dropbox.',
          'Encrypted backup uploaded to Dropbox.',
        ));
      }
    } catch (error) {
      if (mounted) _message(_friendlyError(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _restoreDropboxBackup(CloudBackupFile backup) async {
    final account = _dropboxAccount;
    if (account == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_text('Восстановить данные?', 'Restore data?')),
        content: Text(_text(
          'Текущие данные Lunora будут заменены содержимым выбранной копии. Перед восстановлением создаётся страховочная копия.',
          'Current Lunora data will be replaced by the selected backup. A safety copy is created before restoring.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_text('Отмена', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_text('Продолжить', 'Continue')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final password = await _askPassword(create: false);
    if (password == null) return;

    setState(() => _working = true);
    Directory? temporaryDirectory;
    try {
      temporaryDirectory = await Directory.systemTemp.createTemp('lunora_dropbox_restore_');
      final destination = '${temporaryDirectory.path}/${backup.name}';
      await _dropbox.downloadBackup(
        account: account,
        backup: backup,
        destinationPath: destination,
      );
      await RestoreService.instance.restoreArchive(
        archiveFile: File(destination),
        password: password,
      );
      if (mounted) {
        _message(_text(
          'Данные успешно восстановлены из Dropbox.',
          'Data successfully restored from Dropbox.',
        ));
      }
    } catch (error) {
      if (mounted) _message(_friendlyError(error));
    } finally {
      if (temporaryDirectory != null && await temporaryDirectory.exists()) {
        await temporaryDirectory.delete(recursive: true);
      }
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _deleteDropboxBackup(CloudBackupFile backup) async {
    final account = _dropboxAccount;
    if (account == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_text('Удалить копию из Dropbox?', 'Delete Dropbox backup?')),
        content: Text(backup.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_text('Отмена', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_text('Удалить', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _working = true);
    try {
      await _dropbox.deleteBackup(account: account, backup: backup);
      final backups = await _dropbox.listBackups(account);
      if (mounted) setState(() => _dropboxBackups = backups);
    } catch (error) {
      if (mounted) _message(_friendlyError(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _disconnectDropbox() async {
    final account = _dropboxAccount;
    if (account == null) return;
    setState(() => _working = true);
    try {
      await _dropbox.disconnect(account);
      if (mounted) {
        setState(() {
          _dropboxAccount = null;
          _dropboxBackups = const [];
        });
      }
    } catch (error) {
      if (mounted) _message(_friendlyError(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _refreshBackups() async {
    final account = _account;
    if (account == null) return;
    setState(() => _working = true);
    try {
      final backups = await _googleDrive.listBackups(account);
      if (mounted) setState(() => _backups = backups);
    } catch (error) {
      if (mounted) _message(_friendlyError(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<String?> _askPassword({required bool create}) async {
    final controller = TextEditingController();
    final password = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_text(
          create ? 'Защитить резервную копию' : 'Пароль резервной копии',
          create ? 'Protect backup' : 'Backup password',
        )),
        content: TextField(
          controller: controller,
          obscureText: true,
          autofocus: true,
          decoration: InputDecoration(
            labelText: _text('Пароль', 'Password'),
            helperText: _text(
              'Не менее 12 символов. Lunora не сохраняет этот пароль.',
              'At least 12 characters. Lunora does not store this password.',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(_text('Отмена', 'Cancel')),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text;
              if (value.trim().length < 12) return;
              Navigator.pop(dialogContext, value);
            },
            child: Text(_text('Продолжить', 'Continue')),
          ),
        ],
      ),
    );
    controller.dispose();
    return password;
  }

  Future<void> _createAndUpload() async {
    final account = _account;
    if (account == null) return;
    final password = await _askPassword(create: true);
    if (password == null) return;

    setState(() => _working = true);
    File? archive;
    try {
      archive = await LunoraBackupArchiveService.instance.createArchive(
        password: password,
      );
      final name = archive.uri.pathSegments.last;
      await _googleDrive.uploadBackup(
        account: account,
        localFilePath: archive.path,
        fileName: name,
      );
      final backups = await _googleDrive.listBackups(account);
      if (!mounted) return;
      setState(() => _backups = backups);
      _message(_text(
        'Зашифрованная копия загружена в Google Drive.',
        'Encrypted backup uploaded to Google Drive.',
      ));
    } catch (error) {
      if (mounted) _message(_friendlyError(error));
    } finally {
      // Keep the local .lunora archive as an additional recovery copy.
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _restoreFromCloud(CloudBackupFile backup) async {
    final account = _account;
    if (account == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_text('Восстановить данные?', 'Restore data?')),
        content: Text(_text(
          'Текущие данные Lunora будут заменены содержимым выбранной копии. Перед восстановлением создаётся страховочная копия.',
          'Current Lunora data will be replaced by the selected backup. A safety copy is created before restoring.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_text('Отмена', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_text('Продолжить', 'Continue')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final password = await _askPassword(create: false);
    if (password == null) return;

    setState(() => _working = true);
    Directory? temporaryDirectory;
    try {
      temporaryDirectory = await Directory.systemTemp.createTemp('lunora_cloud_restore_');
      final destination = '${temporaryDirectory.path}/${backup.name}';
      await _googleDrive.downloadBackup(
        account: account,
        backup: backup,
        destinationPath: destination,
      );
      await RestoreService.instance.restoreArchive(
        archiveFile: File(destination),
        password: password,
      );
      if (mounted) {
        _message(_text(
          'Данные успешно восстановлены. Перезапусти разделы Lunora, если они ещё показывают старые данные.',
          'Data restored. Reopen Lunora sections if they still show cached data.',
        ));
      }
    } catch (error) {
      if (mounted) _message(_friendlyError(error));
    } finally {
      if (temporaryDirectory != null && await temporaryDirectory.exists()) {
        await temporaryDirectory.delete(recursive: true);
      }
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _deleteCloudBackup(CloudBackupFile backup) async {
    final account = _account;
    if (account == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_text('Удалить копию из облака?', 'Delete cloud backup?')),
        content: Text(backup.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_text('Отмена', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_text('Удалить', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _working = true);
    try {
      await _googleDrive.deleteBackup(account: account, backup: backup);
      await _refreshBackups();
    } catch (error) {
      if (mounted) _message(_friendlyError(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _disconnect() async {
    final account = _account;
    if (account == null) return;
    setState(() => _working = true);
    try {
      await _googleDrive.disconnect(account);
      if (mounted) {
        setState(() {
          _account = null;
          _backups = const [];
        });
      }
    } catch (error) {
      if (mounted) _message(_friendlyError(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  String _friendlyError(Object error) {
    final value = error.toString();
    if (value.contains('canceled')) {
      return _text('Авторизация отменена.', 'Sign-in was cancelled.');
    }
    return _text('Не удалось выполнить операцию: $value', 'Operation failed: $value');
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value)),
    );
  }

  String _formatSize(int bytes) {
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final account = _account;
    return Scaffold(
      appBar: AppBar(
        title: Text(_text('Облачные аккаунты', 'Cloud accounts')),
        actions: [
          if (account != null)
            IconButton(
              tooltip: _text('Обновить', 'Refresh'),
              onPressed: _working ? null : _refreshBackups,
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: Stack(
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Icon(
                    Icons.cloud_done_outlined,
                    size: 52,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _text('Твои облака, твой выбор', 'Your clouds, your choice'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _text(
                      'Резервные копии шифруются паролем до загрузки. Пароль не отправляется в облако и не сохраняется в Lunora.',
                      'Backups are encrypted with your password before upload. The password is never sent to a cloud provider or stored by Lunora.',
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  const LunoraThemeDivider(height: 36, opacity: 0.58),
                  const SizedBox(height: 12),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.cloud_outlined, size: 30),
                      title: const Text('Dropbox'),
                      subtitle: Text(
                        _dropboxAccount?.displayName ??
                            _text('Не подключён', 'Not connected'),
                      ),
                      trailing: _dropboxAccount == null
                          ? FilledButton(
                              onPressed: _working ? null : _connectDropbox,
                              child: Text(_text('Подключить', 'Connect')),
                            )
                          : IconButton(
                              tooltip: _text('Отключить', 'Disconnect'),
                              onPressed: _working ? null : _disconnectDropbox,
                              icon: const Icon(Icons.link_off),
                            ),
                    ),
                  ),
                  if (_dropboxAccount != null) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _working ? null : _createDropboxBackup,
                        icon: const Icon(Icons.cloud_upload_outlined),
                        label: Text(_text(
                          'Создать и загрузить копию в Dropbox',
                          'Create and upload backup to Dropbox',
                        )),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _text('Резервные копии в Dropbox', 'Dropbox backups'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (_dropboxBackups.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            _text('В Dropbox пока нет копий Lunora.', 'No Lunora backups in Dropbox yet.'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    else
                      for (final backup in _dropboxBackups)
                        Card(
                          child: ListTile(
                            leading: const Icon(Icons.lock_outline),
                            title: Text(backup.name),
                            subtitle: Text(
                              '${backup.createdAt.toLocal()} · ${_formatSize(backup.sizeBytes)}',
                            ),
                            trailing: PopupMenuButton<String>(
                              enabled: !_working,
                              onSelected: (value) {
                                if (value == 'restore') _restoreDropboxBackup(backup);
                                if (value == 'delete') _deleteDropboxBackup(backup);
                              },
                              itemBuilder: (context) => [
                                PopupMenuItem(
                                  value: 'restore',
                                  child: Text(_text('Восстановить', 'Restore')),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(_text('Удалить', 'Delete')),
                                ),
                              ],
                            ),
                          ),
                        ),
                  ],
                  if (_dropboxAccount != null) const SizedBox(height: 24),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.cloud_outlined, size: 30),
                      title: const Text('Google Drive'),
                      subtitle: Text(
                        account?.displayName ??
                            _text('Не подключён', 'Not connected'),
                      ),
                      trailing: account == null
                          ? FilledButton(
                              onPressed: _working ? null : _connectGoogleDrive,
                              child: Text(_text('Подключить', 'Connect')),
                            )
                          : IconButton(
                              tooltip: _text('Отключить', 'Disconnect'),
                              onPressed: _working ? null : _disconnect,
                              icon: const Icon(Icons.link_off),
                            ),
                    ),
                  ),
                  if (account != null) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _working ? null : _createAndUpload,
                        icon: const Icon(Icons.cloud_upload_outlined),
                        label: Text(_text(
                          'Создать и загрузить копию',
                          'Create and upload backup',
                        )),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      _text('Резервные копии в Google Drive', 'Google Drive backups'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    if (_backups.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            _text('В этом аккаунте пока нет копий Lunora.', 'No Lunora backups in this account yet.'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    else
                      for (final backup in _backups)
                        Card(
                          child: ListTile(
                            leading: const Icon(Icons.lock_outline),
                            title: Text(backup.name),
                            subtitle: Text(
                              '${backup.createdAt.toLocal()} · ${_formatSize(backup.sizeBytes)}',
                            ),
                            isThreeLine: false,
                            trailing: PopupMenuButton<String>(
                              enabled: !_working,
                              onSelected: (value) {
                                if (value == 'restore') _restoreFromCloud(backup);
                                if (value == 'delete') _deleteCloudBackup(backup);
                              },
                              itemBuilder: (context) => [
                                PopupMenuItem(
                                  value: 'restore',
                                  child: Text(_text('Восстановить', 'Restore')),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(_text('Удалить', 'Delete')),
                                ),
                              ],
                            ),
                          ),
                        ),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    _text(
                      'Lunora поддерживает резервное копирование в Google Drive и Dropbox.',
                      'Lunora supports cloud backups with Google Drive and Dropbox.',
                    ),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          if (_working)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(),
            ),
        ],
      ),
    );
  }
}
