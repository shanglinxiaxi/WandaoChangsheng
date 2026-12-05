import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'character.dart';
import 'faction.dart';
import 'dungeon.dart';
import 'game_database.dart';

/// Local-first persistence for the two primary game entities.
class CoreGameRepository {
  CoreGameRepository({GameDatabase? database})
      : _database = database ?? GameDatabase.instance;

  final GameDatabase _database;

  Future<void> createCharacterIfEmpty(PlayerCharacter character) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      final existing = await txn.query('characters', columns: ['id'], limit: 1);
      if (existing.isNotEmpty) {
        throw StateError('当前试玩版本只支持创建一名主角');
      }
      await txn.insert('characters', {
        'id': character.id,
        'payload': jsonEncode(character.toJson()),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    });
  }

  Future<void> saveCharacter(PlayerCharacter character) async {
    final db = await _database.database;
    await db.insert(
      'characters',
      {
        'id': character.id,
        'payload': jsonEncode(character.toJson()),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<PlayerCharacter?> loadCharacter(String id) async {
    final db = await _database.database;
    final rows = await db.query('characters', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    final decoded = jsonDecode(rows.single['payload'] as String);
    if (decoded is! Map<String, dynamic>) {
      throw StateError('Character save is invalid');
    }
    return PlayerCharacter.fromJson(decoded);
  }

  Future<List<PlayerCharacter>> loadCharacters() async {
    final db = await _database.database;
    final rows = await db.query('characters', orderBy: 'updated_at DESC');
    return rows.map((row) {
      final decoded = jsonDecode(row['payload'] as String);
      if (decoded is! Map<String, dynamic>) {
        throw StateError('Character save is invalid');
      }
      return PlayerCharacter.fromJson(decoded);
    }).toList(growable: false);
  }

  Future<void> deleteCharacter(String id) async {
    final db = await _database.database;
    await db.delete('characters', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> saveFaction(Faction faction) async {
    final db = await _database.database;
    await db.insert(
      'factions',
      {
        'id': faction.id,
        'payload': jsonEncode(faction.toJson()),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> createFactionForCharacter(
    Faction faction,
    PlayerCharacter character,
  ) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'characters',
        where: 'id = ?',
        whereArgs: [character.id],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('主角存档不存在，无法建立势力');
      final decoded = jsonDecode(rows.single['payload'] as String);
      if (decoded is! Map<String, dynamic>) {
        throw StateError('主角存档损坏，无法建立势力');
      }
      final storedCharacter = PlayerCharacter.fromJson(decoded);
      if (storedCharacter.factionId != null) {
        throw StateError('主角已经加入势力');
      }
      if (!faction.members.containsKey(character.id) ||
          faction.leaderId != character.id) {
        throw StateError('新建势力必须由当前主角担任首任领袖');
      }
      final updatedCharacter = storedCharacter.copyWith(factionId: faction.id);
      await txn.insert('factions', {
        'id': faction.id,
        'payload': jsonEncode(faction.toJson()),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      await txn.update(
        'characters',
        {
          'payload': jsonEncode(updatedCharacter.toJson()),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [character.id],
      );
    });
  }

  Future<Faction?> loadFaction(String id) async {
    final db = await _database.database;
    final rows = await db.query('factions', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    final decoded = jsonDecode(rows.single['payload'] as String);
    if (decoded is! Map<String, dynamic>) {
      throw StateError('Faction save is invalid');
    }
    return Faction.fromJson(decoded);
  }

  Future<List<Faction>> loadFactions() async {
    final db = await _database.database;
    final rows = await db.query('factions', orderBy: 'updated_at DESC');
    return rows.map((row) {
      final decoded = jsonDecode(row['payload'] as String);
      if (decoded is! Map<String, dynamic>) {
        throw StateError('Faction save is invalid');
      }
      return Faction.fromJson(decoded);
    }).toList(growable: false);
  }

  Future<void> deleteFaction(String id) async {
    final db = await _database.database;
    await db.delete('factions', where: 'id = ?', whereArgs: [id]);
  }
  Future<void> saveDungeon(Dungeon dungeon) async {
    final db = await _database.database;
    await db.insert(
      'world_archives',
      {
        'id': dungeon.id,
        'payload': jsonEncode(dungeon.toJson()),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Dungeon>> loadDungeons() async {
    final db = await _database.database;
    final rows = await db.query('world_archives', orderBy: 'updated_at DESC');
    return rows.map((row) {
      final decoded = jsonDecode(row['payload'] as String);
      if (decoded is! Map<String, dynamic>) {
        throw StateError('Dungeon save is invalid');
      }
      return Dungeon.fromJson(decoded);
    }).toList(growable: false);
  }

  Future<void> replaceDungeonsWithFusion(
    List<String> consumedIds,
    Dungeon fused,
  ) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      for (final id in consumedIds) {
        await txn.delete('world_archives', where: 'id = ?', whereArgs: [id]);
      }
      await txn.insert(
        'world_archives',
        {
          'id': fused.id,
          'payload': jsonEncode(fused.toJson()),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<void> deleteDungeon(String id) async {
    final db = await _database.database;
    await db.delete('world_archives', where: 'id = ?', whereArgs: [id]);
  }
}
