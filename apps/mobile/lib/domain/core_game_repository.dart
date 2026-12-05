import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'character.dart';
import 'cultivation_system.dart';
import 'faction.dart';
import 'dungeon.dart';
import 'game_database.dart';
import 'valley_world_engine.dart';
import 'society_simulation.dart';
import 'world_transaction_engine.dart';

class WorldTickResult {
  const WorldTickResult({
    required this.valley,
    required this.society,
    required this.ledger,
    required this.events,
    this.integrated,
  });

  final ValleyActionResult valley;
  final SocietySettlement society;
  final List<Map<String, Object?>> ledger;
  final List<Map<String, Object?>> events;
  final IntegratedWorldState? integrated;
}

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

  Future<void> saveCharacterAndCultivation(
    PlayerCharacter character,
    CultivationState state,
  ) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      await txn.insert('characters', {
        'id': character.id,
        'payload': jsonEncode(character.toJson()),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.insert('app_meta', {
        'key': 'cultivation:${character.id}',
        'value': jsonEncode(state.toJson()),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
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

  Future<ValleyWorldState> loadValleyWorldState({
    String worldId = 'hegu_zhou',
  }) async {
    final db = await _database.database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'valley_world_state',
        where: 'world_id = ?',
        whereArgs: [worldId],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        final decoded = jsonDecode(rows.single['payload'] as String);
        if (decoded is! Map<String, dynamic>) {
          throw StateError('世界存档损坏，无法读取');
        }
        return ValleyWorldState.fromJson(decoded);
      }
      return ValleyWorldState(worldId: worldId);
    });
  }

  Future<void> saveValleyWorldState(
    ValleyWorldState state, {
    String worldId = 'hegu_zhou',
  }) async {
    final db = await _database.database;
    await db.insert(
      'valley_world_state',
      {
        'world_id': worldId,
        'payload': jsonEncode(state.toJson()),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<ValleyActionResult> settleValleyAction({
    required String actionId,
    required ValleyActionType action,
    String? actorId,
    String worldId = 'hegu_zhou',
  }) async {
    if (actionId.trim().isEmpty) throw ArgumentError('行动编号不能为空');
    final db = await _database.database;
    return db.transaction((txn) async {
      final receiptRows = await txn.query(
        'world_action_receipts',
        where: 'action_id = ?',
        whereArgs: [actionId],
        limit: 1,
      );
      if (receiptRows.isNotEmpty) {
        final stored = jsonDecode(receiptRows.single['result_payload'] as String);
        if (stored is! Map<String, dynamic>) {
          throw StateError('行动回执损坏，拒绝重复结算');
        }
        final replay = _decodeValleyResult(stored);
        if (replay.action != action ||
            replay.state.worldId != worldId ||
            (actorId != null && replay.actorId != actorId)) {
          throw StateError('行动编号已被其他行动使用，拒绝错误重放');
        }
        return replay;
      }

      final stateRows = await txn.query(
        'valley_world_state',
        where: 'world_id = ?',
        whereArgs: [worldId],
        limit: 1,
      );
      final current = stateRows.isEmpty
          ? ValleyWorldState(worldId: worldId)
          : ValleyWorldState.fromJson(
              jsonDecode(stateRows.single['payload'] as String)
                  as Map<String, dynamic>,
            );
      final result = const ValleyWorldEngine().apply(
        current,
        actionId: actionId,
        action: action,
        actorId: actorId,
      );
      final now = DateTime.now().toUtc().toIso8601String();
      await txn.insert(
        'valley_world_state',
        {
          'world_id': worldId,
          'payload': jsonEncode(result.state.toJson()),
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      for (final delta in result.deltas) {
        await txn.insert('world_resource_ledger', {
          'world_id': worldId,
          'action_id': actionId,
          'actor_id': result.actorId,
          'resource': delta.resource,
          'delta': delta.delta,
          'day': result.state.day,
          'created_at': now,
        });
      }
      await txn.insert('world_events', {
        'id': result.eventId,
        'world_id': worldId,
        'action_id': actionId,
        'actor_id': result.actorId,
        'day': result.state.day,
        'event_type': action.name,
        'payload': jsonEncode({
          'summary': result.summary,
          'actorId': result.actorId,
          'actorName': result.state.actorName,
          'deltas': result.deltas
              .map((delta) => {
                    'resource': delta.resource,
                    'delta': delta.delta,
                  })
              .toList(),
        }),
        'created_at': now,
      });
      await txn.insert('world_action_receipts', {
        'action_id': actionId,
        'world_id': worldId,
        'result_payload': jsonEncode(_encodeValleyResult(result)),
        'created_at': now,
      });
      return result;
    });
  }

  /// Commits one simulation day across the legacy valley state and the
  /// society state. Both projections, their ledgers, and replay receipts share
  /// one SQLite transaction boundary.
  Future<WorldTickResult> settleWorldTick({
    required String tickId,
    required ValleyActionType action,
    required SocietyWorldState initialSocietyState,
    String? actorId,
    String worldId = 'hegu_zhou',
    IntegratedWorldState? initialIntegratedState,
  }) async {
    if (tickId.trim().isEmpty) throw ArgumentError('世界事务编号不能为空');
    final db = await _database.database;
    return db.transaction((txn) async {
      final prior = await txn.query('world_tick_receipts',
          where: 'tick_id = ?', whereArgs: [tickId], limit: 1);
      if (prior.isNotEmpty) {
        final decoded = jsonDecode(prior.single['result_payload'] as String);
        if (decoded is! Map<String, dynamic>) {
          throw StateError('世界事务回执损坏，拒绝重放');
        }
        final valleyJson = decoded['valley'];
        final societyJson = decoded['society'];
        if (valleyJson is! Map<String, dynamic> ||
            societyJson is! Map<String, dynamic>) {
          throw StateError('世界事务回执缺少完整领域状态');
        }
        final valley = _decodeValleyResult(valleyJson);
        if (valley.action != action ||
            valley.state.worldId != worldId ||
            (actorId != null && valley.actorId != actorId)) {
          throw StateError('世界事务编号已用于其他行动，拒绝错误重放');
        }
        final societyState = societyJson['state'];
        final summaries = societyJson['summaries'];
        if (societyState is! Map<String, dynamic> || summaries is! List) {
          throw StateError('社会模拟事务回执格式无效');
        }
        final integratedJson = decoded['integrated'];
        final integrated = integratedJson is Map<String, dynamic>
            ? IntegratedWorldState.fromJson(integratedJson)
            : null;
        final ledger = await txn.query(
          'world_resource_ledger',
          where: 'world_id = ?',
          whereArgs: [worldId],
          orderBy: 'id ASC',
        );
        final events = await txn.query(
          'world_events',
          where: 'world_id = ?',
          whereArgs: [worldId],
          orderBy: 'day ASC, id ASC',
        );
        return WorldTickResult(
          valley: valley,
          society: SocietySettlement(
            SocietyWorldState.fromJson(societyState),
            summaries.cast<String>(),
          ),
          ledger: ledger,
          events: events,
          integrated: integrated,
        );
      }

      final valleyRows = await txn.query('valley_world_state',
          where: 'world_id = ?', whereArgs: [worldId], limit: 1);
      var valley = valleyRows.isEmpty
          ? ValleyWorldState(worldId: worldId)
          : ValleyWorldState.fromJson(
              jsonDecode(valleyRows.single['payload'] as String)
                  as Map<String, dynamic>);

      final societyRows = await txn.query('society_world_state',
          where: 'world_id = ?', whereArgs: [worldId], limit: 1);
      final integratedRows = await txn.query(
        'integrated_world_state',
        where: 'world_id = ?',
        whereArgs: [worldId],
        limit: 1,
      );
      var integrated = integratedRows.isEmpty
          ? (initialIntegratedState ?? IntegratedWorldState(society: initialSocietyState))
          : IntegratedWorldState.fromJson(
              jsonDecode(integratedRows.single['payload'] as String)
                  as Map<String, dynamic>);
      var society = integratedRows.isEmpty
          ? (societyRows.isEmpty
              ? initialSocietyState
              : SocietyWorldState.fromJson(
                  jsonDecode(societyRows.single['payload'] as String)
                      as Map<String, dynamic>))
          : integrated.society;
      if (integratedRows.isEmpty && initialIntegratedState != null) {
        integrated = IntegratedWorldState(
          society: society,
          land: initialIntegratedState.land,
          buildings: initialIntegratedState.buildings,
          projects: initialIntegratedState.projects,
          stocks: initialIntegratedState.stocks,
          health: initialIntegratedState.health,
          contractors: initialIntegratedState.contractors,
          events: initialIntegratedState.events,
          map: initialIntegratedState.map,
        );
      }

      const coupler = SocietyValleyCoupler();
      String? migrationSummary;
      if (societyRows.isNotEmpty &&
          society.couplingVersion < SocietyValleyCoupler.currentCouplingVersion) {
        if (valleyRows.isNotEmpty) {
          society = coupler.migrateLegacyState(society, valley);
          migrationSummary = '旧版数据合并：仓廪+${valley.grain}石、市场+${valley.marketGrain}石、财政+${valley.treasury}两、仓容+${valley.granaryCapacity}；人口与耕地保留较大有效总量';
        } else {
          society = coupler.markCoupled(society);
          migrationSummary = '旧版社会数据设为地区经济权威来源；未发现旧河谷存档，不导入默认初始资源';
        }
      } else {
        society = coupler.markCoupled(society);
      }

      // Repair date drift left by the old two-call UI flow inside this same
      // transaction. Missing social days are simulated; missing valley days
      // advance only the calendar marker, without inventing player actions.
      var reconciliationDay = 0;
      while (society.day < valley.day) {
        integrated = IntegratedWorldState(
          society: society,
          land: integrated.land,
          buildings: integrated.buildings,
          projects: integrated.projects,
          stocks: integrated.stocks,
          health: integrated.health,
          contractors: integrated.contractors,
          events: integrated.events,
          map: integrated.map,
        );
        final reconciled = const WorldTransactionEngine().execute(
          initial: integrated,
          transactionId: '$tickId:reconcile:${society.day}',
          intents: const [],
          advanceDay: true,
        );
        integrated = reconciled.state;
        society = integrated.society;
        reconciliationDay++;
        if (reconciliationDay > 10000) {
          throw StateError('社会日期差距过大，拒绝自动追赶');
        }
      }
      while (valley.day < society.day) {
        valley = const ValleyWorldEngine().advanceDateForReconciliation(valley);
        reconciliationDay++;
        if (reconciliationDay > 10000) {
          throw StateError('河谷日期差距过大，拒绝自动追赶');
        }
      }

      if (valley.day != society.day) {
        throw StateError('世界日期无法对齐，事务已取消');
      }

      final societyBeforeTick = society;
      valley = coupler.projectSocietyToValley(valley, society);
      final actionResult = const ValleyWorldEngine().apply(
        valley,
        actionId: tickId,
        action: action,
        actorId: actorId,
      );
      society = coupler.applyValleyToSociety(society, actionResult.state, action: action);
      final societyAfterAction = society;
      integrated = IntegratedWorldState(
        society: societyAfterAction,
        land: integrated.land,
        buildings: integrated.buildings,
        projects: integrated.projects,
        stocks: integrated.stocks,
        health: integrated.health,
        contractors: integrated.contractors,
        events: integrated.events,
        map: integrated.map,
      );
      final integratedBeforeSettlement = integrated;
      final integratedResult = const WorldTransactionEngine().execute(
        initial: integrated,
        transactionId: tickId,
        intents: const [],
        advanceDay: true,
      );
      integrated = integratedResult.state;
      final baseSocietyResult = SocietySettlement(
        integrated.society,
        integratedResult.summaries,
      );
      final societyResult = migrationSummary == null
          ? baseSocietyResult
          : SocietySettlement(
              baseSocietyResult.state,
              [migrationSummary, ...baseSocietyResult.summaries],
            );
      final coupledValleyState = coupler.projectSocietyToValley(
        actionResult.state,
        societyResult.state,
      );
      if (coupledValleyState.day != societyResult.state.day) {
        throw StateError('两个领域引擎推进后的日期不一致，事务已取消');
      }
      final valleyResult = ValleyActionResult(
        state: coupledValleyState,
        actionId: actionResult.actionId,
        action: actionResult.action,
        actorId: actionResult.actorId,
        summary: actionResult.summary,
        deltas: actionResult.deltas,
        eventId: actionResult.eventId,
      );

      final now = DateTime.now().toUtc().toIso8601String();
      await txn.insert('valley_world_state', {
        'world_id': worldId,
        'payload': jsonEncode(valleyResult.state.toJson()),
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.insert('society_world_state', {
        'world_id': worldId,
        'payload': jsonEncode(societyResult.state.toJson()),
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.insert('integrated_world_state', {
        'world_id': worldId,
        'payload': jsonEncode(integrated.toJson()),
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      for (final delta in valleyResult.deltas) {
        await txn.insert('world_resource_ledger', {
          'world_id': worldId,
          'action_id': tickId,
          'actor_id': valleyResult.actorId,
          'resource': delta.resource,
          'delta': delta.delta,
          'day': valleyResult.state.day,
          'created_at': now,
        });
      }
      await txn.insert('world_events', {
        'id': valleyResult.eventId,
        'world_id': worldId,
        'action_id': tickId,
        'actor_id': valleyResult.actorId,
        'day': valleyResult.state.day,
        'event_type': action.name,
        'payload': jsonEncode({
          'summary': valleyResult.summary,
          'actorId': valleyResult.actorId,
          'actorName': valleyResult.state.actorName,
          'deltas': valleyResult.deltas
              .map((delta) => {
                    'resource': delta.resource,
                    'delta': delta.delta,
                  })
              .toList(),
          'societySummaries': societyResult.summaries,
        }),
        'created_at': now,
      });
      Future<void> recordSocietyDelta(String resource, int delta) async {
        if (delta == 0) return;
        await txn.insert('world_resource_ledger', {
          'world_id': worldId,
          'action_id': tickId,
          'actor_id': 'society-engine',
          'resource': 'society:$resource',
          'delta': delta,
          'day': valleyResult.state.day,
          'created_at': now,
        });
      }

      final beforeActionHouseholds = {
        for (final item in societyBeforeTick.households) item.id: item,
      };
      final afterActionHouseholds = {
        for (final item in societyAfterAction.households) item.id: item,
      };
      for (final id in {...beforeActionHouseholds.keys, ...afterActionHouseholds.keys}) {
        final before = beforeActionHouseholds[id];
        final after = afterActionHouseholds[id];
        await recordSocietyDelta('household:$id:grain:action',
            (after?.grain ?? 0) - (before?.grain ?? 0));
      }

      final beforeHouseholds = afterActionHouseholds;
      final afterHouseholds = {
        for (final item in societyResult.state.households) item.id: item,
      };
      for (final id in {...beforeHouseholds.keys, ...afterHouseholds.keys}) {
        final before = beforeHouseholds[id];
        final after = afterHouseholds[id];
        await recordSocietyDelta('household:$id:grain',
            (after?.grain ?? 0) - (before?.grain ?? 0));
        await recordSocietyDelta('household:$id:population',
            (after?.population ?? 0) - (before?.population ?? 0));
        await recordSocietyDelta('household:$id:farmland',
            (after?.farmland ?? 0) - (before?.farmland ?? 0));
        await recordSocietyDelta('household:$id:children',
            (after?.childCount ?? 0) - (before?.childCount ?? 0));
        await recordSocietyDelta('household:$id:adults',
            (after?.adultCount ?? 0) - (before?.adultCount ?? 0));
        await recordSocietyDelta('household:$id:elders',
            (after?.elderCount ?? 0) - (before?.elderCount ?? 0));
      }

      final beforeRegions = {
        for (final item in societyAfterAction.regions) item.id: item,
      };
      final afterRegions = {
        for (final item in societyResult.state.regions) item.id: item,
      };
      for (final id in {...beforeRegions.keys, ...afterRegions.keys}) {
        final before = beforeRegions[id];
        final after = afterRegions[id];
        await recordSocietyDelta('region:$id:warehouse',
            (after?.warehouse ?? 0) - (before?.warehouse ?? 0));
        await recordSocietyDelta('region:$id:field-grain',
            (after?.fieldGrain ?? 0) - (before?.fieldGrain ?? 0));
        await recordSocietyDelta('region:$id:market',
            (after?.market ?? 0) - (before?.market ?? 0));
        await recordSocietyDelta('region:$id:treasury',
            (after?.treasury ?? 0) - (before?.treasury ?? 0));
        await recordSocietyDelta('region:$id:price',
            (after?.price ?? 0) - (before?.price ?? 0));
        await recordSocietyDelta('region:$id:order',
            (after?.order ?? 0) - (before?.order ?? 0));
      }

      final beforePeople = {
        for (final item in societyBeforeTick.people) item.id: item,
      };
      final afterPeople = {
        for (final item in societyResult.state.people) item.id: item,
      };
      for (final id in {...beforePeople.keys, ...afterPeople.keys}) {
        final before = beforePeople[id];
        final after = afterPeople[id];
        await recordSocietyDelta('person:$id:energy',
            (after?.energy ?? 0) - (before?.energy ?? 0));
        await recordSocietyDelta('person:$id:experience',
            (after?.experience ?? 0) - (before?.experience ?? 0));
        await recordSocietyDelta('person:$id:workload',
            (after?.workload ?? 0) - (before?.workload ?? 0));
        await recordSocietyDelta('person:$id:skill',
            (after?.skill ?? 0) - (before?.skill ?? 0));
      }

      final integratedLedgerAction = '$tickId:integrated';
      final beforeIntegratedTreasury = {
        for (final item in integratedBeforeSettlement.society.regions)
          item.id: item.treasury,
      };
      final afterIntegratedTreasury = {
        for (final item in integrated.society.regions) item.id: item.treasury,
      };
      for (final id in {...beforeIntegratedTreasury.keys, ...afterIntegratedTreasury.keys}) {
        final delta = (afterIntegratedTreasury[id] ?? 0) - (beforeIntegratedTreasury[id] ?? 0);
        if (delta != 0) {
          await txn.insert('world_resource_ledger', {
            'world_id': worldId,
            'action_id': integratedLedgerAction,
            'actor_id': 'world-transaction',
            'resource': 'integrated:region:$id:treasury',
            'delta': delta,
            'day': integrated.society.day,
            'created_at': now,
          });
        }
      }
      final beforeStocks = {
        for (final item in integratedBeforeSettlement.stocks)
          item.regionId: item.items,
      };
      final afterStocks = {
        for (final item in integrated.stocks) item.regionId: item.items,
      };
      for (final regionId in {...beforeStocks.keys, ...afterStocks.keys}) {
        final before = beforeStocks[regionId] ?? const <String, int>{};
        final after = afterStocks[regionId] ?? const <String, int>{};
        for (final resource in {...before.keys, ...after.keys}) {
          final delta = (after[resource] ?? 0) - (before[resource] ?? 0);
          if (delta != 0) {
            await txn.insert('world_resource_ledger', {
              'world_id': worldId,
              'action_id': integratedLedgerAction,
              'actor_id': 'world-transaction',
              'resource': 'integrated:$regionId:$resource',
              'delta': delta,
              'day': integrated.society.day,
              'created_at': now,
            });
          }
        }
      }
      final priorIntegratedEvents = integratedBeforeSettlement.events
          .map((event) => event.id).toSet();
      for (final event in integrated.events.where(
        (event) => !priorIntegratedEvents.contains(event.id),
      )) {
        await txn.insert('world_events', {
          'id': '$worldId:${event.id}',
          'world_id': worldId,
          'action_id': '$integratedLedgerAction:${event.id}',
          'actor_id': 'world-transaction',
          'day': event.day,
          'event_type': event.type,
          'payload': jsonEncode(event.toJson()),
          'created_at': now,
        });
      }

      await txn.insert('world_action_receipts', {
        'action_id': tickId,
        'world_id': worldId,
        'result_payload': jsonEncode(_encodeValleyResult(valleyResult)),
        'created_at': now,
      });
      await txn.insert('society_day_receipts', {
        'settlement_id': tickId,
        'world_id': worldId,
        'result_payload': jsonEncode({
          'state': societyResult.state.toJson(),
          'summaries': societyResult.summaries,
        }),
        'created_at': now,
      });
      await txn.insert('world_tick_receipts', {
        'tick_id': tickId,
        'world_id': worldId,
        'result_payload': jsonEncode({
          'valley': _encodeValleyResult(valleyResult),
          'society': {
            'state': societyResult.state.toJson(),
            'summaries': societyResult.summaries,
          },
          'integrated': integrated.toJson(),
        }),
        'created_at': now,
      });

      final ledger = await txn.query(
        'world_resource_ledger',
        where: 'world_id = ?',
        whereArgs: [worldId],
        orderBy: 'id ASC',
      );
      final events = await txn.query(
        'world_events',
        where: 'world_id = ?',
        whereArgs: [worldId],
        orderBy: 'day ASC, id ASC',
      );
      return WorldTickResult(
        valley: valleyResult,
        society: societyResult,
        ledger: ledger,
        events: events,
        integrated: integrated,
      );
    });
  }

  Future<List<Map<String, Object?>>> loadValleyLedger({
    String worldId = 'hegu_zhou',
  }) async {
    final db = await _database.database;
    return db.query(
      'world_resource_ledger',
      where: 'world_id = ?',
      whereArgs: [worldId],
      orderBy: 'id ASC',
    );
  }

  Future<List<Map<String, Object?>>> loadValleyEvents({
    String worldId = 'hegu_zhou',
  }) async {
    final db = await _database.database;
    return db.query(
      'world_events',
      where: 'world_id = ?',
      whereArgs: [worldId],
      orderBy: 'day ASC, id ASC',
    );
  }

  Map<String, Object?> _encodeValleyResult(ValleyActionResult result) => {
        'state': result.state.toJson(),
        'actionId': result.actionId,
        'action': result.action.name,
        'actorId': result.actorId,
        'summary': result.summary,
        'eventId': result.eventId,
        'deltas': result.deltas
            .map((delta) => {
                  'resource': delta.resource,
                  'delta': delta.delta,
                })
            .toList(),
      };

  ValleyActionResult _decodeValleyResult(Map<String, dynamic> json) {
    final state = json['state'];
    final deltas = json['deltas'];
    if (state is! Map<String, dynamic> || deltas is! List) {
      throw StateError('行动回执格式无效');
    }
    final actionName = json['action'] as String;
    final action = ValleyActionType.values.firstWhere(
      (item) => item.name == actionName,
      orElse: () => throw StateError('行动回执包含未知行动'),
    );
    return ValleyActionResult(
      state: ValleyWorldState.fromJson(state),
      actionId: json['actionId'] as String,
      action: action,
      actorId: json['actorId'] as String? ?? 'governor_1',
      summary: json['summary'] as String,
      eventId: json['eventId'] as String,
      deltas: deltas.map((item) {
        if (item is! Map<String, dynamic>) {
          throw StateError('行动资源流水格式无效');
        }
        return ValleyResourceDelta(
          item['resource'] as String,
          item['delta'] as int,
        );
      }).toList(growable: false),
    );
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
        final storedJson = jsonDecode(existing.single['payload'] as String);
        if (storedJson is! Map<String, dynamic>) {
          throw StateError('秘境存档损坏，不能结算探索奖励');
        }
        final storedDungeon = Dungeon.fromJson(storedJson);
        if (storedDungeon.rewardClaimed ||
            storedDungeon.disposition == DungeonDisposition.destroyed ||
            storedDungeon.disposition == DungeonDisposition.consumed) {
          throw StateError('该秘境已经结算或失效，不能重复领取探索奖励');
        }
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
        'payload': jsonEncode(dungeon.copyWith(rewardClaimed: true).toJson()),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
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

  Future<SocietyWorldState> loadSocietyWorldState({
    String worldId = 'hegu_zhou',
  }) async {
    final db = await _database.database;
    final rows = await db.query('society_world_state',
        where: 'world_id = ?', whereArgs: [worldId], limit: 1);
    if (rows.isEmpty) return const SocietyWorldState();
    final decoded = jsonDecode(rows.single['payload'] as String);
    if (decoded is! Map<String, dynamic>) {
      throw StateError('社会模拟存档损坏');
    }
    return SocietyWorldState.fromJson(decoded);
  }

  Future<void> saveSocietyWorldState(
    SocietyWorldState state, {String worldId = 'hegu_zhou'}
  ) async {
    const SocietyTaskGraph().validate(state);
    final db = await _database.database;
    await db.transaction((txn) async {
      final now = DateTime.now().toUtc().toIso8601String();
      await txn.insert('society_world_state', {
        'world_id': worldId,
        'payload': jsonEncode(state.toJson()),
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      final integratedRows = await txn.query(
        'integrated_world_state',
        where: 'world_id = ?',
        whereArgs: [worldId],
        limit: 1,
      );
      if (integratedRows.isNotEmpty) {
        final decoded = jsonDecode(integratedRows.single['payload'] as String);
        if (decoded is! Map<String, dynamic>) {
          throw StateError('综合世界存档损坏，拒绝覆盖');
        }
        final current = IntegratedWorldState.fromJson(decoded);
        final updated = IntegratedWorldState(
          society: state,
          land: current.land,
          buildings: current.buildings,
          projects: current.projects,
          stocks: current.stocks,
          health: current.health,
          contractors: current.contractors,
          events: current.events,
          schemaVersion: current.schemaVersion,
          map: current.map,
        );
        await txn.insert('integrated_world_state', {
          'world_id': worldId,
          'payload': jsonEncode(updated.toJson()),
          'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<IntegratedWorldState> loadIntegratedWorldState({
    String worldId = 'hegu_zhou',
  }) async {
    final db = await _database.database;
    final rows = await db.query(
      'integrated_world_state',
      where: 'world_id = ?',
      whereArgs: [worldId],
      limit: 1,
    );
    if (rows.isNotEmpty) {
      final decoded = jsonDecode(rows.single['payload'] as String);
      if (decoded is! Map<String, dynamic>) {
        throw StateError('综合世界存档损坏');
      }
      return IntegratedWorldState.fromJson(decoded);
    }
    final legacyRows = await db.query(
      'society_world_state',
      where: 'world_id = ?',
      whereArgs: [worldId],
      limit: 1,
    );
    if (legacyRows.isEmpty) {
      return const IntegratedWorldState(society: SocietyWorldState());
    }
    final legacy = jsonDecode(legacyRows.single['payload'] as String);
    if (legacy is! Map<String, dynamic>) {
      throw StateError('旧版社会模拟存档损坏');
    }
    return IntegratedWorldState(
      society: SocietyWorldState.fromJson(legacy),
    );
  }

  Future<void> saveIntegratedWorldState(
    IntegratedWorldState state, {
    String worldId = 'hegu_zhou',
  }) async {
    const SocietyTaskGraph().validate(state.society);
    final db = await _database.database;
    await db.transaction((txn) async {
      final now = DateTime.now().toUtc().toIso8601String();
      await txn.insert('integrated_world_state', {
        'world_id': worldId,
        'payload': jsonEncode(state.toJson()),
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.insert('society_world_state', {
        'world_id': worldId,
        'payload': jsonEncode(state.society.toJson()),
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<WorldTransactionResult> executeIntegratedWorldTick({
    required String tickId,
    required IntegratedWorldState initialState,
    required List<WorldIntent> intents,
    String worldId = 'hegu_zhou',
    bool advanceDay = true,
  }) async {
    if (tickId.trim().isEmpty) throw ArgumentError('世界时间片编号不能为空');
    final db = await _database.database;
    return db.transaction((txn) async {
      final receipts = await txn.query(
        'integrated_world_tick_receipts',
        where: 'tick_id = ? AND world_id = ?',
        whereArgs: [tickId, worldId],
        limit: 1,
      );
      if (receipts.isNotEmpty) {
        final decoded = jsonDecode(receipts.single['result_payload'] as String);
        if (decoded is! Map<String, dynamic>) {
          throw StateError('综合世界事务回执损坏');
        }
        final stateJson = decoded['state'];
        if (stateJson is! Map<String, dynamic>) {
          throw StateError('综合世界事务状态损坏');
        }
        return WorldTransactionResult(
          state: IntegratedWorldState.fromJson(stateJson),
          summaries: (decoded['summaries'] as List).cast<String>(),
        );
      }

      final rows = await txn.query(
        'integrated_world_state',
        where: 'world_id = ?',
        whereArgs: [worldId],
        limit: 1,
      );
      IntegratedWorldState current;
      if (rows.isNotEmpty) {
        final decoded = jsonDecode(rows.single['payload'] as String);
        if (decoded is! Map<String, dynamic>) {
          throw StateError('综合世界存档损坏');
        }
        current = IntegratedWorldState.fromJson(decoded);
      } else {
        final legacyRows = await txn.query(
          'society_world_state',
          where: 'world_id = ?',
          whereArgs: [worldId],
          limit: 1,
        );
        if (legacyRows.isEmpty) {
          current = initialState;
        } else {
          final decoded = jsonDecode(legacyRows.single['payload'] as String);
          if (decoded is! Map<String, dynamic>) {
            throw StateError('旧版社会模拟存档损坏');
          }
          current = IntegratedWorldState(
            society: SocietyWorldState.fromJson(decoded),
            land: initialState.land,
            buildings: initialState.buildings,
            projects: initialState.projects,
            stocks: initialState.stocks,
            health: initialState.health,
            contractors: initialState.contractors,
            events: initialState.events,
            map: initialState.map,
          );
        }
      }

      final result = const WorldTransactionEngine().execute(
        initial: current,
        transactionId: tickId,
        intents: intents,
        advanceDay: advanceDay,
      );
      const taskGraph = SocietyTaskGraph();
      taskGraph.validate(result.state.society);
      final now = DateTime.now().toUtc().toIso8601String();
      await txn.insert(
        'integrated_world_state',
        {
          'world_id': worldId,
          'payload': jsonEncode(result.state.toJson()),
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert('society_world_state', {
        'world_id': worldId,
        'payload': jsonEncode(result.state.society.toJson()),
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      final previousTreasury = {
        for (final region in current.society.regions) region.id: region.treasury,
      };
      final nextTreasury = {
        for (final region in result.state.society.regions) region.id: region.treasury,
      };
      final previousStocks = {
        for (final stock in current.stocks) stock.regionId: stock.items,
      };
      final nextStocks = {
        for (final stock in result.state.stocks) stock.regionId: stock.items,
      };
      final ledgerActionId = '$worldId:$tickId';
      final regionIds = {...previousTreasury.keys, ...nextTreasury.keys};
      for (final regionId in regionIds) {
        final delta = (nextTreasury[regionId] ?? 0) - (previousTreasury[regionId] ?? 0);
        if (delta != 0) {
          await txn.insert('world_resource_ledger', {
            'world_id': worldId,
            'action_id': ledgerActionId,
            'actor_id': 'world_transaction',
            'resource': '$regionId:treasury',
            'delta': delta,
            'day': current.society.day,
            'created_at': now,
          });
        }
      }
      final stockRegions = {...previousStocks.keys, ...nextStocks.keys};
      for (final regionId in stockRegions) {
        final before = previousStocks[regionId] ?? const <String, int>{};
        final after = nextStocks[regionId] ?? const <String, int>{};
        final resourceNames = {...before.keys, ...after.keys};
        for (final resource in resourceNames) {
          final delta = (after[resource] ?? 0) - (before[resource] ?? 0);
          if (delta != 0) {
            await txn.insert('world_resource_ledger', {
              'world_id': worldId,
              'action_id': ledgerActionId,
              'actor_id': 'world_transaction',
              'resource': '$regionId:$resource',
              'delta': delta,
              'day': current.society.day,
              'created_at': now,
            });
          }
        }
      }

      final previousEventIds = current.events.map((event) => event.id).toSet();
      for (final event in result.state.events.where(
        (event) => !previousEventIds.contains(event.id),
      )) {
        await txn.insert('world_events', {
          'id': '$worldId:${event.id}',
          'world_id': worldId,
          'action_id': '$ledgerActionId:${event.id}',
          'actor_id': 'world_transaction',
          'day': event.day,
          'event_type': event.type,
          'payload': jsonEncode(event.toJson()),
          'created_at': now,
        });
      }

      await txn.insert('integrated_world_tick_receipts', {
        'tick_id': tickId,
        'world_id': worldId,
        'result_payload': jsonEncode({
          'state': result.state.toJson(),
          'summaries': result.summaries,
        }),
        'created_at': now,
      });
      return result;
    });
  }

  Future<SocietySettlement> settleSocietyDay({
    required String settlementId,
    required SocietyWorldState initialState,
    String worldId = 'hegu_zhou',
  }) async {
    if (settlementId.trim().isEmpty) throw ArgumentError('结算编号不能为空');
    final db = await _database.database;
    return db.transaction((txn) async {
      final receipts = await txn.query('society_day_receipts',
          where: 'settlement_id = ?', whereArgs: [settlementId], limit: 1);
      if (receipts.isNotEmpty) {
        final decoded = jsonDecode(receipts.single['result_payload'] as String);
        if (decoded is! Map<String, dynamic>) throw StateError('社会结算回执损坏');
        final result = decoded['state'];
        if (result is! Map<String, dynamic>) throw StateError('社会结算状态损坏');
        return SocietySettlement(
          SocietyWorldState.fromJson(result),
          (decoded['summaries'] as List).cast<String>(),
        );
      }
      final rows = await txn.query('society_world_state',
          where: 'world_id = ?', whereArgs: [worldId], limit: 1);
      final current = rows.isEmpty
          ? initialState
          : SocietyWorldState.fromJson(
              jsonDecode(rows.single['payload'] as String) as Map<String, dynamic>);
      final result = const SocietySimulationEngine().settleDay(current);
      final now = DateTime.now().toUtc().toIso8601String();
      await txn.insert('society_world_state', {
        'world_id': worldId,
        'payload': jsonEncode(result.state.toJson()),
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.insert('society_day_receipts', {
        'settlement_id': settlementId,
        'world_id': worldId,
        'result_payload': jsonEncode({
          'state': result.state.toJson(),
          'summaries': result.summaries,
        }),
        'created_at': now,
      });
      return result;
    });
  }

}
