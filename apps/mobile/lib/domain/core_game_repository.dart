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

  Future<PlayerCharacter?> preserveDungeonAndReward(
    Dungeon dungeon, {
    String? characterId,
    int experienceReward = 30,
  }) async {
    if (dungeon.disposition != DungeonDisposition.preserved) {
      throw ArgumentError('只能保存已保留的秘境');
    }
    if (experienceReward < 0) {
      throw ArgumentError.value(experienceReward, 'experienceReward');
    }
    final db = await _database.database;
    return db.transaction((txn) async {
      final existing = await txn.query(
        'world_archives',
        where: 'id = ?',
        whereArgs: [dungeon.id],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        throw StateError('该秘境已经保存，不能重复领取探索奖励');
      }
      PlayerCharacter? updatedCharacter;
      if (characterId != null) {
        final rows = await txn.query(
          'characters',
          where: 'id = ?',
          whereArgs: [characterId],
          limit: 1,
        );
        if (rows.isEmpty) throw StateError('主角存档不存在，无法结算探索奖励');
        final decoded = jsonDecode(rows.single['payload'] as String);
        if (decoded is! Map<String, dynamic>) {
          throw StateError('主角存档损坏，无法结算探索奖励');
        }
        updatedCharacter = PlayerCharacter.fromJson(decoded)
            .gainExperience(experienceReward);
        await txn.update(
          'characters',
          {
            'payload': jsonEncode(updatedCharacter.toJson()),
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [characterId],
        );
      }
      await txn.insert('world_archives', {
        'id': dungeon.id,
        'payload': jsonEncode(dungeon.toJson()),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      return updatedCharacter;
    });
  }

  Future<List<Dungeon>> loadDungeons() async {
    final db = await _database.database;
    final rows = await db.query('world_archives', orderBy: 'updated_at ASC');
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
    if (fused.disposition != DungeonDisposition.preserved) {
      throw ArgumentError('融合结果必须以已保留状态写入世界档案');
    }
    final db = await _database.database;
    final uniqueIds = consumedIds.toSet();
    if (uniqueIds.length != 2 || uniqueIds.contains(fused.id)) {
      throw ArgumentError('融合必须消耗两处不同的父秘境');
    }
    final expectedParents = fused.parentIds.toSet();
    if (expectedParents.length != 2 || !expectedParents.containsAll(uniqueIds)) {
      throw ArgumentError('融合结果的来源谱系与消耗对象不一致');
    }
    await db.transaction((txn) async {
      final placeholders = List.filled(uniqueIds.length, '?').join(',');
      final rows = await txn.query(
        'world_archives',
        where: 'id IN ($placeholders)',
        whereArgs: uniqueIds.toList(),
      );
      if (rows.length != uniqueIds.length) {
        throw StateError('父秘境存档不存在或已被消耗，不能重复融合');
      }
      for (final row in rows) {
        final decoded = jsonDecode(row['payload'] as String);
        if (decoded is! Map<String, dynamic>) {
          throw StateError('父秘境存档损坏，已取消融合');
        }
        final parent = Dungeon.fromJson(decoded);
        if (parent.disposition != DungeonDisposition.preserved) {
          throw StateError('只有已保留的秘境才能融合');
        }
      }
      for (final id in uniqueIds) {
        await txn.delete('world_archives', where: 'id = ?', whereArgs: [id]);
      }
      await txn.insert(
        'world_archives',
        {
          'id': fused.id,
          'payload': jsonEncode(fused.toJson()),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
      );
    });
  }

  Future<void> deleteDungeon(String id) async {
    final db = await _database.database;
    await db.delete('world_archives', where: 'id = ?', whereArgs: [id]);
  }
}
