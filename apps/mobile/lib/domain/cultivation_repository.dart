import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'cultivation_system.dart';
import 'game_database.dart';

class CultivationRepository {
  CultivationRepository({GameDatabase? database})
      : _database = database ?? GameDatabase.instance;

  final GameDatabase _database;

  String _key(String characterId) => 'cultivation:$characterId';

  Future<CultivationState?> load(String characterId) async {
    final db = await _database.database;
    final rows = await db.query('app_meta',
      columns: ['value'], where: 'key = ?', whereArgs: [_key(characterId)], limit: 1);
    if (rows.isEmpty) return null;
    final decoded = jsonDecode(rows.single['value'] as String);
    if (decoded is! Map<String, dynamic>) throw StateError('修行存档格式无效');
    return CultivationState.fromJson(decoded);
  }

  Future<void> save(String characterId, CultivationState state) async {
    if (characterId.trim().isEmpty) throw ArgumentError('人物编号不能为空');
    final db = await _database.database;
    await db.insert('app_meta', {
      'key': _key(characterId),
      'value': jsonEncode(state.toJson()),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
