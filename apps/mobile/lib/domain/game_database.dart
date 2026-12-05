import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class GameDatabase {
  GameDatabase._();
  static final GameDatabase instance = GameDatabase._();
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final root = await getDatabasesPath();
    final db = await openDatabase(
      p.join(root, 'wandao_game.db'),
      version: 1,
      onConfigure: (db) async { await db.execute('PRAGMA foreign_keys = ON'); },
      onCreate: (db, version) async {
        await db.execute('''CREATE TABLE items(
          id TEXT PRIMARY KEY, name TEXT NOT NULL, category TEXT NOT NULL,
          stack_limit INTEGER NOT NULL, description TEXT NOT NULL)''');
        await db.execute('''CREATE TABLE inventory(
          item_id TEXT PRIMARY KEY REFERENCES items(id),
          quantity INTEGER NOT NULL CHECK(quantity >= 0))''');
        await db.execute('''CREATE TABLE inventory_ledger(
          id INTEGER PRIMARY KEY AUTOINCREMENT, item_id TEXT NOT NULL,
          delta INTEGER NOT NULL, source_type TEXT NOT NULL,
          source_id TEXT NOT NULL, note TEXT NOT NULL, created_at TEXT NOT NULL,
          UNIQUE(item_id, source_type, source_id))''');
        await db.execute('''CREATE TABLE sign_in_state(
          id INTEGER PRIMARY KEY CHECK(id = 1), schema_version INTEGER NOT NULL,
          total_days INTEGER NOT NULL CHECK(total_days >= 0),
          last_sign_in_date TEXT, claimed_milestones TEXT NOT NULL)''');
        await db.execute('''CREATE TABLE app_meta(
          key TEXT PRIMARY KEY, value TEXT NOT NULL)''');
      },
    );
    _database = db;
    return db;
  }

  Future<void> closeForTests() async {
    await _database?.close();
    _database = null;
  }
}
