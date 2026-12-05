import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:wandao_changsheng/domain/core_game_repository.dart';
import 'package:wandao_changsheng/domain/game_database.dart';
import 'package:wandao_changsheng/domain/valley_world_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GameDatabase database;
  late CoreGameRepository repository;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    database = GameDatabase(testPath: inMemoryDatabasePath);
    repository = CoreGameRepository(database: database);
  });

  tearDown(() async => database.closeForTests());

  test('actions advance the world clock exactly one day', () {
    const engine = ValleyWorldEngine();
    const initial = ValleyWorldState();
    final result = engine.apply(
      initial,
      actionId: 'harvest-1',
      action: ValleyActionType.harvest,
    );
    expect(result.state.day, 2);
    expect(result.state.grain, 120);
    expect(result.state.actorEnergy, 9);
    expect(result.deltas.single.resource, 'grain');
    expect(result.deltas.single.delta, 20);
  });

  test('harvest cannot exceed granary capacity', () {
    const engine = ValleyWorldEngine();
    const full = ValleyWorldState(grain: 120);
    expect(
      () => engine.apply(
        full,
        actionId: 'harvest-full',
        action: ValleyActionType.harvest,
      ),
      throwsStateError,
    );
  });

  test('trade consumes grain and credits treasury with matching value', () {
    const engine = ValleyWorldEngine();
    const initial = ValleyWorldState(grain: 80, grainPrice: 7);
    final result = engine.apply(
      initial,
      actionId: 'trade-1',
      action: ValleyActionType.openTrade,
    );
    expect(result.state.grain, 60);
    expect(result.state.treasury, 220);
    expect(result.deltas.map((item) => item.delta), [-20, 140]);
  });

  test('relief requires both treasury and grain', () {
    const engine = ValleyWorldEngine();
    expect(
      () => engine.apply(
        const ValleyWorldState(grain: 9),
        actionId: 'relief-no-grain',
        action: ValleyActionType.relief,
      ),
      throwsStateError,
    );
  });

  test('repository commits state ledger event and receipt once', () async {
    final first = await repository.settleValleyAction(
      actionId: 'unique-harvest',
      action: ValleyActionType.harvest,
    );
    final repeated = await repository.settleValleyAction(
      actionId: 'unique-harvest',
      action: ValleyActionType.harvest,
    );
    expect(repeated.state.toJson(), first.state.toJson());
    expect((await repository.loadValleyWorldState()).day, 2);
    expect(await repository.loadValleyLedger(), hasLength(1));
    expect(await repository.loadValleyEvents(), hasLength(1));
  });

  test('failed action does not advance time or create ledger entries', () async {
    await repository.loadValleyWorldState();
    await expectLater(
      repository.settleValleyAction(
        actionId: 'bad-relief',
        action: ValleyActionType.relief,
      ),
      throwsStateError,
    );
    expect((await repository.loadValleyWorldState()).day, 1);
    expect(await repository.loadValleyLedger(), isEmpty);
    expect(await repository.loadValleyEvents(), isEmpty);
  });

  test('world simulation schema is version 4 and keeps legacy tables', () async {
    final db = await database.database;
    expect(await db.getVersion(), 4);
    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    final names = rows.map((row) => row['name']).toSet();
    expect(names, containsAll([
      'items',
      'inventory',
      'sign_in_state',
      'characters',
      'factions',
      'world_archives',
      'valley_world_state',
      'world_action_receipts',
      'world_resource_ledger',
      'world_events',
    ]));
  });
}
