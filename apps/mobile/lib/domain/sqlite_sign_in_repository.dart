import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'game_database.dart';
import 'game_inventory_repository.dart';
import 'game_item.dart';
import 'sign_in_milestone.dart';
import 'sign_in_repository.dart';
import 'sign_in_state.dart';
import 'sign_in_service.dart';

class SqliteSignInRepository implements SignInRepository {
  SqliteSignInRepository({GameDatabase? database})
      : _database = database ?? GameDatabase.instance,
        _inventory = GameInventoryRepository(database: database);
  final GameDatabase _database;
  final GameInventoryRepository _inventory;

  Future<void> initialize() async {
    final db = await _database.database;
    await _inventory.seedCatalog();
    await db.insert('sign_in_state', {
      'id': 1, 'schema_version': 1, 'total_days': 0,
      'last_sign_in_date': null, 'claimed_milestones': '[]',
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  @override
  Future<SignInState> load() async {
    await initialize();
    final db = await _database.database;
    final rows = await db.query('sign_in_state', where: 'id = 1');
    if (rows.isEmpty) throw StateError('Sign-in save missing');
    final row = rows.single;
    final claims = jsonDecode(row['claimed_milestones'] as String);
    if (claims is! List || claims.any((value) => value is! String)) {
      throw StateError('Sign-in claim ledger is corrupt');
    }
    return SignInState(
      schemaVersion: row['schema_version'] as int,
      totalDays: row['total_days'] as int,
      lastSignInDate: row['last_sign_in_date'] as String?,
      claimedMilestoneIds: claims.cast<String>(),
    );
  }

  Future<SignInOutcome> signInAtomically(DateTime now) async {
    await initialize();
    final db = await _database.database;
    return db.transaction((txn) async {
      final rows = await txn.query('sign_in_state', where: 'id = 1');
      if (rows.isEmpty) throw StateError('Sign-in save missing');
      final row = rows.single;
      final claims = (jsonDecode(row['claimed_milestones'] as String) as List)
          .cast<String>();
      final current = SignInState(
        schemaVersion: row['schema_version'] as int,
        totalDays: row['total_days'] as int,
        lastSignInDate: row['last_sign_in_date'] as String?,
        claimedMilestoneIds: claims,
      );
      final outcome = const SignInService().signIn(current, now);
      if (outcome.result == SignInResult.success) {
        await txn.update('sign_in_state', {
          'schema_version': 1, 'total_days': outcome.state.totalDays,
          'last_sign_in_date': outcome.state.lastSignInDate,
          'claimed_milestones': jsonEncode(outcome.state.claimedMilestoneIds),
        }, where: 'id = 1');
      }
      return outcome;
    });
  }

  @override
  Future<void> saveSignIn(SignInState state) async {
    await initialize();
    final db = await _database.database;
    await db.transaction((txn) async {
      await txn.update('sign_in_state', {
        'schema_version': 1, 'total_days': state.totalDays,
        'last_sign_in_date': state.lastSignInDate,
        'claimed_milestones': jsonEncode(state.claimedMilestoneIds),
      }, where: 'id = 1');
    });
  }

  @override
  Future<bool> commitMilestoneClaim({
    required SignInState updatedState,
    required SignInMilestone milestone,
  }) async {
    final item = GameItemCatalog.get(milestone.rewardKey);
    if (item == null || milestone.quantity <= 0 || milestone.quantity > 10) {
      throw StateError('Reward definition is not permitted');
    }
    await initialize();
    final db = await _database.database;
    return db.transaction((txn) async {
      final stateRows = await txn.query('sign_in_state', where: 'id = 1');
      if (stateRows.isEmpty) throw StateError('Sign-in save missing');
      final row = stateRows.single;
      final claims = (jsonDecode(row['claimed_milestones'] as String) as List)
          .cast<String>();
      if (claims.contains(milestone.id)) return false;
      if ((row['total_days'] as int) < milestone.days) return false;
      final nextClaims = [...claims, milestone.id];
      final inventoryRows = await txn.query('inventory', columns: ['quantity'],
        where: 'item_id = ?', whereArgs: [item.id]);
      final current = inventoryRows.isEmpty ? 0 : inventoryRows.first['quantity'] as int;
      final next = current + milestone.quantity;
      if (next > 999999999 || next > item.stackLimit * 100000) {
        throw StateError('Reward exceeds inventory capacity');
      }
      await txn.insert('inventory', {'item_id': item.id, 'quantity': next},
        conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.insert('inventory_ledger', {
        'item_id': item.id, 'delta': milestone.quantity,
        'source_type': 'sign_in_milestone', 'source_id': milestone.id,
        'note': '累计签到里程碑：${milestone.title}',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      await txn.update('sign_in_state', {
        'schema_version': 1, 'claimed_milestones': jsonEncode(nextClaims),
      }, where: 'id = 1');
      return true;
    });
  }
}
