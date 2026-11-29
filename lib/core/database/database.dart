import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as mobile_sqlite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../storage/storage_service.dart';
import 'database_migrations.dart';

class LunoraDatabase {
  LunoraDatabase._();

  static final LunoraDatabase instance = LunoraDatabase._();

  static const int databaseVersion = 27;
  static const String databaseName = 'lunora.db';

  Database? _database;
  void Function(String stage)? onStartupStage;

  void _reportStage(String stage) {
    onStartupStage?.call(stage);
  }

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }

    _reportStage('Ожидание завершения открытия SQLite…');
    _database = await _openDatabase();
    _reportStage('SQLite вернула соединение. База открыта.');
    return _database!;
  }

  Future<Database> _openDatabase() async {
    _reportStage('Подготовка папки данных…');
    final databaseDirectory = await StorageService.instance.dataDirectory;
    final databasePath = p.join(databaseDirectory.path, databaseName);
    _reportStage('Открытие SQLite…');
    _reportStage('Открытие SQLite: запуск onCreate/onUpgrade…');
    final openedDatabase = await openDatabaseAtPath(
      databasePath,
      options: OpenDatabaseOptions(
        version: databaseVersion,
        onConfigure: _onConfigure,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
    _reportStage('Открытие SQLite завершено.');
    return openedDatabase;
  }

  /// Opens an existing database path using the platform's native SQLite
  /// implementation. Used by restore validation as well as the main database.
  static Future<Database> openDatabaseAtPath(
    String path, {
    OpenDatabaseOptions? options,
  }) async {
    final databaseOptions = options ?? OpenDatabaseOptions();

    if (Platform.isWindows) {
      sqfliteFfiInit();
      return databaseFactoryFfi.openDatabase(path, options: databaseOptions);
    }

    if (Platform.isAndroid || Platform.isIOS) {
      return mobile_sqlite.openDatabase(path, options: databaseOptions);
    }

    throw UnsupportedError(
      'Lunora database is not configured for ${Platform.operatingSystem}.',
    );
  }

  Future<void> _onConfigure(Database db) async {
    _reportStage('Настройка SQLite…');
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    _reportStage('Создание таблиц базы данных…');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS settings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        setting_key TEXT NOT NULL UNIQUE,
        setting_value TEXT,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS favorites (
        id TEXT PRIMARY KEY,
        source_module TEXT NOT NULL,
        source_record_id TEXT NOT NULL,
        created_at TEXT NOT NULL,
        UNIQUE(source_module, source_record_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS import_history (
        id TEXT PRIMARY KEY,
        file_name TEXT NOT NULL,
        source_module TEXT,
        imported_at TEXT NOT NULL,
        imported_count INTEGER DEFAULT 0,
        status TEXT NOT NULL,
        details TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS export_history (
        id TEXT PRIMARY KEY,
        file_name TEXT NOT NULL,
        source_module TEXT,
        exported_at TEXT NOT NULL,
        status TEXT NOT NULL,
        details TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS notes (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        content TEXT,
        source_module TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    _reportStage('Миграция базы данных 1–$version…');
    await DatabaseMigrations.migrate(db, 1, version, onProgress: _reportStage);
    _reportStage('База данных подготовлена. Завершение запуска…');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    _reportStage('Обновление базы данных $oldVersion–$newVersion…');
    await DatabaseMigrations.migrate(db, oldVersion, newVersion, onProgress: _reportStage);
  }

  Future<void> close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }
}
