import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class GameDatabase {
  GameDatabase({this.testPath});
  static final GameDatabase instance = GameDatabase();
  final String? testPath;
  Database? _database;
  Future<Database>? _opening;

  Future<Database> get database async {
    if (_database != null) return _database!;
    return _opening ??= _open();
  }

  Future<Database> _open() async {
    final root = testPath == null ? await getDatabasesPath() : p.dirname(testPath!);
    final db = await openDatabase(
      testPath ?? p.join(root, 'wandao_game.db'),
      version: 8,
      onConfigure: (database) async {
        await database.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (database, version) async {
        await database.execute('''CREATE TABLE items(
          id TEXT PRIMARY KEY, name TEXT NOT NULL, category TEXT NOT NULL,
          stack_limit INTEGER NOT NULL, description TEXT NOT NULL)''');
        await database.execute('''CREATE TABLE inventory(
          item_id TEXT PRIMARY KEY REFERENCES items(id),
          quantity INTEGER NOT NULL CHECK(quantity >= 0))''');
        await database.execute('''CREATE TABLE inventory_ledger(
          id INTEGER PRIMARY KEY AUTOINCREMENT, item_id TEXT NOT NULL,
          delta INTEGER NOT NULL, source_type TEXT NOT NULL,
          source_id TEXT NOT NULL, note TEXT NOT NULL, created_at TEXT NOT NULL,
          UNIQUE(item_id, source_type, source_id))''');
        await database.execute('''CREATE TABLE sign_in_state(
          id INTEGER PRIMARY KEY CHECK(id = 1), schema_version INTEGER NOT NULL,
          total_days INTEGER NOT NULL CHECK(total_days >= 0),
          last_sign_in_date TEXT, claimed_milestones TEXT NOT NULL)''');
        await database.execute('''CREATE TABLE app_meta(
          key TEXT PRIMARY KEY, value TEXT NOT NULL)''');
        await _createCoreTables(database);
        await _createWorldTables(database);
        await _createSimulationTables(database);
        await _createSocietyTables(database);
        await _createWorldTickTables(database);
        await _createIntegratedWorldTables(database);
      },
      onUpgrade: (database, oldVersion, newVersion) async {
        if (oldVersion < 2) await _createCoreTables(database);
        if (oldVersion < 3) await _createWorldTables(database);
        if (oldVersion < 4) {
          await _createSimulationTables(database);
        } else if (oldVersion < 5) {
          await _upgradeActorLedger(database);
        }
        if (oldVersion < 6) await _createSocietyTables(database);
        if (oldVersion < 7) await _createWorldTickTables(database);
        if (oldVersion < 8) await _createIntegratedWorldTables(database);
      },
    );
    _database = db;
    return db;
  }

  Future<void> _createWorldTables(DatabaseExecutor database) async {
    await database.execute('''CREATE TABLE IF NOT EXISTS world_archives(
      id TEXT PRIMARY KEY, payload TEXT NOT NULL, updated_at TEXT NOT NULL)''');
  }

  Future<void> _createCoreTables(DatabaseExecutor database) async {
    await database.execute('''CREATE TABLE IF NOT EXISTS characters(
      id TEXT PRIMARY KEY, payload TEXT NOT NULL, updated_at TEXT NOT NULL)''');
    await database.execute('''CREATE TABLE IF NOT EXISTS factions(
      id TEXT PRIMARY KEY, payload TEXT NOT NULL, updated_at TEXT NOT NULL)''');
  }


  Future<void> _createSimulationTables(DatabaseExecutor database) async {
    await database.execute('''CREATE TABLE IF NOT EXISTS valley_world_state(
      world_id TEXT PRIMARY KEY, payload TEXT NOT NULL, updated_at TEXT NOT NULL)''');
    await database.execute('''CREATE TABLE IF NOT EXISTS world_action_receipts(
      action_id TEXT PRIMARY KEY, world_id TEXT NOT NULL,
      result_payload TEXT NOT NULL, created_at TEXT NOT NULL)''');
    await database.execute('''CREATE TABLE IF NOT EXISTS world_resource_ledger(
      id INTEGER PRIMARY KEY AUTOINCREMENT, world_id TEXT NOT NULL,
      action_id TEXT NOT NULL, actor_id TEXT NOT NULL DEFAULT 'system',
      resource TEXT NOT NULL, delta INTEGER NOT NULL,
      day INTEGER NOT NULL, created_at TEXT NOT NULL,
      UNIQUE(action_id, resource))''');
    await database.execute('''CREATE TABLE IF NOT EXISTS world_events(
      id TEXT PRIMARY KEY, world_id TEXT NOT NULL, action_id TEXT NOT NULL,
      actor_id TEXT NOT NULL DEFAULT 'system',
      day INTEGER NOT NULL, event_type TEXT NOT NULL, payload TEXT NOT NULL,
      created_at TEXT NOT NULL, UNIQUE(world_id, action_id))''');
  }


  Future<void> _createSocietyTables(DatabaseExecutor database) async {
    await database.execute('''CREATE TABLE IF NOT EXISTS society_world_state(
      world_id TEXT PRIMARY KEY, payload TEXT NOT NULL, updated_at TEXT NOT NULL)''');
    await database.execute('''CREATE TABLE IF NOT EXISTS society_day_receipts(
      settlement_id TEXT PRIMARY KEY, world_id TEXT NOT NULL,
      result_payload TEXT NOT NULL, created_at TEXT NOT NULL)''');
  }

  Future<void> _createWorldTickTables(DatabaseExecutor database) async {
    await database.execute('''CREATE TABLE IF NOT EXISTS world_tick_receipts(
      tick_id TEXT PRIMARY KEY, world_id TEXT NOT NULL,
      result_payload TEXT NOT NULL, created_at TEXT NOT NULL)''');
  }

  Future<void> _createIntegratedWorldTables(DatabaseExecutor database) async {
    await database.execute('''CREATE TABLE IF NOT EXISTS integrated_world_state(
      world_id TEXT PRIMARY KEY, payload TEXT NOT NULL, updated_at TEXT NOT NULL)''');
    await database.execute('''CREATE TABLE IF NOT EXISTS integrated_world_tick_receipts(
      tick_id TEXT NOT NULL, world_id TEXT NOT NULL,
      result_payload TEXT NOT NULL, created_at TEXT NOT NULL,
      PRIMARY KEY(tick_id, world_id))''');
  }

  Future<void> _upgradeActorLedger(DatabaseExecutor database) async {
    await database.execute(
      "ALTER TABLE world_resource_ledger ADD COLUMN actor_id TEXT NOT NULL DEFAULT 'system'",
    );
    await database.execute(
      "ALTER TABLE world_events ADD COLUMN actor_id TEXT NOT NULL DEFAULT 'system'",
    );
  }

  Future<void> closeForTests() async {
    await _database?.close();
    _database = null;
    _opening = null;
  }
}
