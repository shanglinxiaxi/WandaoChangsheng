import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'game_database.dart';
import 'battle_arena.dart';

class SavedBattleRecord {
  const SavedBattleRecord({
    required this.id,
    required this.day,
    required this.result,
    required this.playerTactic,
  });
  final String id;
  final int day;
  final BattleResult result;
  final BattleTactic playerTactic;

  Map<String, Object?> toJson() => {
    'id': id,
    'day': day,
    'stage': result.stage,
    'seed': result.seed,
    'outcome': result.outcome.name,
    'rounds': result.rounds,
    'playerRemainingHealth': result.playerRemainingHealth,
    'enemyRemainingHealth': result.enemyRemainingHealth,
    'reward': result.reward,
    'enemyTactic': result.enemyTactic.name,
    'playerTactic': playerTactic.name,
    'log': result.log.map((entry) => {
      'round': entry.round,
      'actor': entry.actor,
      'description': entry.description,
      'damage': entry.damage,
    }).toList(),
  };

  factory SavedBattleRecord.fromJson(Map<String, dynamic> json) {
    final log = (json['log'] as List? ?? const []).map((raw) {
      final item = Map<String, dynamic>.from(raw as Map);
      return BattleLogEntry(
        round: item['round'] as int,
        actor: item['actor'] as String,
        description: item['description'] as String,
        damage: item['damage'] as int,
      );
    }).toList();
    final result = BattleResult(
      seed: json['seed'] as int,
      stage: json['stage'] as int,
      outcome: BattleOutcome.values.firstWhere((x) => x.name == json['outcome']),
      rounds: json['rounds'] as int,
      playerRemainingHealth: json['playerRemainingHealth'] as int,
      enemyRemainingHealth: json['enemyRemainingHealth'] as int,
      reward: json['reward'] as int,
      log: log,
      enemyTactic: BattleTactic.values.firstWhere((x) => x.name == json['enemyTactic']),
    );
    return SavedBattleRecord(
      id: json['id'] as String,
      day: json['day'] as int,
      result: result,
      playerTactic: BattleTactic.values.firstWhere((x) => x.name == json['playerTactic']),
    );
  }
}

class BattleHistoryRepository {
  BattleHistoryRepository({GameDatabase? database})
      : _database = database ?? GameDatabase.instance;
  final GameDatabase _database;
  static const _key = 'battle_history:v1';

  Future<List<SavedBattleRecord>> load() async {
    final db = await _database.database;
    final rows = await db.query('app_meta', columns: ['value'],
      where: 'key = ?', whereArgs: [_key], limit: 1);
    if (rows.isEmpty) return const [];
    final decoded = jsonDecode(rows.single['value'] as String);
    if (decoded is! List) throw StateError('战斗记录存档格式无效');
    return decoded.map((item) => SavedBattleRecord.fromJson(
      Map<String, dynamic>.from(item as Map))).toList(growable: false);
  }

  Future<void> append(SavedBattleRecord record) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      final rows = await txn.query('app_meta', columns: ['value'],
        where: 'key = ?', whereArgs: [_key], limit: 1);
      final current = rows.isEmpty
          ? <SavedBattleRecord>[]
          : (jsonDecode(rows.single['value'] as String) as List)
              .map((item) => SavedBattleRecord.fromJson(
                Map<String, dynamic>.from(item as Map))).toList();
      if (current.any((item) => item.id == record.id)) return;
      final next = [record, ...current].take(100).toList();
      await txn.insert('app_meta', {
        'key': _key,
        'value': jsonEncode(next.map((item) => item.toJson()).toList()),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }
}
