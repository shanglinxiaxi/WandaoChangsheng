import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'game_database.dart';
import 'relationship_system.dart';

class RelationshipRepository {
  RelationshipRepository({GameDatabase? database})
      : _database = database ?? GameDatabase.instance;
  final GameDatabase _database;
  String _key(String worldId) => 'relationships:$worldId';

  Future<List<CharacterRelationship>> load({String worldId = 'hegu_zhou'}) async {
    final db = await _database.database;
    final rows = await db.query('app_meta', columns: ['value'],
      where: 'key = ?', whereArgs: [_key(worldId)], limit: 1);
    if (rows.isEmpty) return const [];
    final decoded = jsonDecode(rows.single['value'] as String);
    if (decoded is! List) throw StateError('人物关系存档格式无效');
    return decoded.map((item) => CharacterRelationship.fromJson(
      Map<String, dynamic>.from(item as Map))).toList(growable: false);
  }

  Future<void> save(List<CharacterRelationship> relationships, {String worldId = 'hegu_zhou'}) async {
    final db = await _database.database;
    await db.insert('app_meta', {
      'key': _key(worldId),
      'value': jsonEncode(relationships.map((item) => item.toJson()).toList()),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
