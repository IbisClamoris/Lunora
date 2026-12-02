import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:lunora/core/database/database_migrations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('migration 28 creates attachment and multi-link tables with cascade', () async {
    sqfliteFfiInit();
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) async {
          await db.execute('CREATE TABLE settings (id INTEGER PRIMARY KEY AUTOINCREMENT, setting_key TEXT NOT NULL UNIQUE, setting_value TEXT, updated_at TEXT NOT NULL)');
          await db.execute('CREATE TABLE favorites (id TEXT PRIMARY KEY, source_module TEXT NOT NULL, source_record_id TEXT NOT NULL, created_at TEXT NOT NULL, UNIQUE(source_module, source_record_id))');
          await db.execute('CREATE TABLE import_history (id TEXT PRIMARY KEY, file_name TEXT NOT NULL, source_module TEXT, imported_at TEXT NOT NULL, imported_count INTEGER DEFAULT 0, status TEXT NOT NULL, details TEXT)');
          await db.execute('CREATE TABLE export_history (id TEXT PRIMARY KEY, file_name TEXT NOT NULL, source_module TEXT, exported_at TEXT NOT NULL, status TEXT NOT NULL, details TEXT)');
          await db.execute('CREATE TABLE notes (id TEXT PRIMARY KEY, title TEXT NOT NULL, content TEXT, source_module TEXT, created_at TEXT NOT NULL, updated_at TEXT NOT NULL)');
        },
      ),
    );
    try {
      await DatabaseMigrations.migrate(db, 1, 27);
      await DatabaseMigrations.migrate(db, 27, 28);
      await DatabaseMigrations.migrate(db, 27, 28);
      final tables = (await db.rawQuery("SELECT name FROM sqlite_master WHERE type='table'"))
          .map((row) => row['name']).toSet();
      expect(tables, containsAll(['knowledge_attachments', 'knowledge_links']));
      await db.insert('knowledge_entries', {
        'id': 'entry-1', 'title': 'Test', 'content': '', 'category': 'Другое',
        'tags': '[]', 'source_url': null, 'sort_order': 0,
        'created_at': '2026-01-01', 'updated_at': '2026-01-01',
      });
      await db.insert('knowledge_links', {
        'id': 'link-1', 'entry_id': 'entry-1', 'title': 'Site',
        'url': 'https://example.com', 'created_at': '2026-01-01',
      });
      await db.delete('knowledge_entries', where: 'id = ?', whereArgs: ['entry-1']);
      expect(await db.query('knowledge_links'), isEmpty);
    } finally {
      await db.close();
    }
  });
}
