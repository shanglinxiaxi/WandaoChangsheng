import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'game_database.dart';
import 'progression_names.dart';

class ProgressionNamesRepository {
  ProgressionNamesRepository({GameDatabase? database})
      : _database = database ?? GameDatabase.instance;
  final GameDatabase _database;
  static const _key = 'progression_names';

  Future<ProgressionNames> load() async {
    final db = await _database.database;
    final rows = await db.query('app_meta', columns: ['value'],
      where: 'key = ?', whereArgs: [_key], limit: 1);
    if (rows.isEmpty) return const ProgressionNames();
    final decoded = jsonDecode(rows.single['value'] as String);
    if (decoded is! Map<String, dynamic>) throw StateError('名称设定存档格式无效');
    return ProgressionNames.fromJson(decoded);
  }

  Future<void> save(ProgressionNames names) async {
    final db = await _database.database;
    await db.insert('app_meta', {
      'key': _key,
      'value': jsonEncode(names.toJson()),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
