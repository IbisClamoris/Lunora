import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../database/database.dart';
import '../storage/storage_service.dart';

/// Creates portable, password-protected Lunora backup archives.
///
/// The archive is a ZIP container encrypted by the archive library. The
/// password is supplied for this operation only and is never persisted.
class LunoraBackupArchiveService {
  LunoraBackupArchiveService._();

  static final instance = LunoraBackupArchiveService._();
  static const _uuid = Uuid();
  static const archiveFormatVersion = 1;

  bool _isCreating = false;

  Future<File> createArchive({required String password}) async {
    if (_isCreating) {
      throw StateError('Создание резервной копии уже выполняется.');
    }
    if (password.trim().length < 12) {
      throw ArgumentError('Пароль резервной копии должен содержать не менее 12 символов.');
    }

    _isCreating = true;
    Directory? staging;
    var databaseClosed = false;
    ZipFileEncoder? encoder;

    try {
      final database = await LunoraDatabase.instance.database;
      final databasePath = database.path;
      final sourceDatabase = File(databasePath);
      if (!await sourceDatabase.exists()) {
        throw StateError('Файл базы данных Lunora не найден.');
      }

      final checkpoint = await database.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
      if (checkpoint.isEmpty || checkpoint.first['busy'] != 0) {
        throw StateError('Не удалось подготовить базу данных к резервному копированию.');
      }

      await LunoraDatabase.instance.close();
      databaseClosed = true;

      final backupDirectory = await StorageService.instance.backupsDirectory;
      final id = _uuid.v4();
      staging = Directory(p.join(backupDirectory.path, '.lunora_stage_$id'));
      await staging.create(recursive: true);

      final dbSnapshot = File(p.join(staging.path, 'database', 'lunora.db'));
      await dbSnapshot.parent.create(recursive: true);
      await sourceDatabase.copy(dbSnapshot.path);

      final inventory = <String, String>{};
      await _addFileToInventory(dbSnapshot, staging, inventory);

      final attachments = await StorageService.instance.attachmentsDirectory;
      final covers = await StorageService.instance.coversDirectory;
      await _copyDirectoryContents(attachments, staging, 'attachments', inventory);
      await _copyDirectoryContents(covers, staging, 'covers', inventory);

      final manifest = <String, Object?>{
        'format': 'lunora-backup',
        'formatVersion': archiveFormatVersion,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'databaseSchemaVersion': LunoraDatabase.databaseVersion,
        'platform': Platform.operatingSystem,
        'files': inventory,
      };

      final manifestFile = File(p.join(staging.path, 'manifest.json'));
      await manifestFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(manifest),
        flush: true,
      );

      final timestamp = _timestamp(DateTime.now());
      final archiveFile = File(
        p.join(backupDirectory.path, 'lunora_backup_${timestamp}_${id.substring(0, 8)}.lunora'),
      );

      encoder = ZipFileEncoder(password: password);
      encoder.create(archiveFile.path);
      await for (final entity in staging.list(recursive: true, followLinks: false)) {
        if (entity is! File) continue;
        final relative = p.relative(entity.path, from: staging.path)
            .split(p.separator).join('/');
        await encoder.addFile(entity, relative);
      }
      await encoder.close();
      encoder = null;

      if (!await archiveFile.exists() || await archiveFile.length() == 0) {
        throw StateError('Не удалось сформировать архив резервной копии.');
      }

      return archiveFile;
    } catch (_) {
      if (encoder != null) {
        try {
          await encoder.close();
        } catch (_) {
          // Preserve the original failure.
        }
      }
      rethrow;
    } finally {
      if (staging != null && await staging.exists()) {
        await staging.delete(recursive: true);
      }
      try {
        if (databaseClosed) {
          await LunoraDatabase.instance.database;
        }
      } finally {
        _isCreating = false;
      }
    }
  }

  Future<void> _copyDirectoryContents(
    Directory source,
    Directory staging,
    String archiveFolder,
    Map<String, String> inventory,
  ) async {
    if (!await source.exists()) return;

    await for (final entity in source.list(recursive: true, followLinks: false)) {
      if (entity is! File) continue;
      final relative = p.relative(entity.path, from: source.path);
      final destination = File(p.join(staging.path, archiveFolder, relative));
      await destination.parent.create(recursive: true);
      await entity.copy(destination.path);
      await _addFileToInventory(destination, staging, inventory);
    }
  }

  Future<void> _addFileToInventory(
    File file,
    Directory staging,
    Map<String, String> inventory,
  ) async {
    final relative = p.relative(file.path, from: staging.path)
        .split(p.separator).join('/');
    final digest = await sha256.bind(file.openRead()).first;
    inventory[relative] = digest.toString();
  }

  String _timestamp(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year}${two(date.month)}${two(date.day)}_'
        '${two(date.hour)}${two(date.minute)}${two(date.second)}';
  }
}
