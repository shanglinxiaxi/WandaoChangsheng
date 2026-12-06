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

  test('full causal chain moves grain from field to warehouse to market to treasury', () {
    const engine = ValleyWorldEngine();
    var state = const ValleyWorldState();
    final production = engine.apply(
      state,
      actionId: 'chain-production',
      action: ValleyActionType.harvest,
    );
    state = production.state;
    expect(state.fieldGrain, 50);
    expect(state.grain, 100);

    final storage = engine.apply(
      state,
      actionId: 'chain-storage',
      action: ValleyActionType.store,
    );
    state = storage.state;
    expect(state.fieldGrain, 30);
    expect(state.grain, 120);

    final transport = engine.apply(
      state,
      actionId: 'chain-transport',
      action: ValleyActionType.transport,
    );
    state = transport.state;
    expect(state.grain, 100);
    expect(state.marketGrain, 20);
    expect(state.treasury, 78);

    final trade = engine.apply(
      state,
      actionId: 'chain-trade',
      action: ValleyActionType.openTrade,
    );
    state = trade.state;
    expect(state.marketGrain, 0);
    expect(state.treasury, 278);
    expect(state.grainPrice, 9);
  });

  test('tax and relief use population, grain and treasury constraints', () {
    const engine = ValleyWorldEngine();
    final taxed = engine.apply(
      const ValleyWorldState(),
      actionId: 'tax-1',
      action: ValleyActionType.collectTax,
    );
    expect(taxed.state.grain, 105);
    expect(taxed.state.order, 59);
    expect(taxed.deltas.any((delta) => delta.resource == 'grain' && delta.delta == 5), isTrue);

    final relief = engine.apply(
      taxed.state,
      actionId: 'relief-1',
      action: ValleyActionType.relief,
    );
    expect(relief.state.grain, 95);
    expect(relief.state.treasury, 65);
    expect(relief.state.order, 69);
  });

  test('production and tax cannot be repeated within one 90-day quarter', () {
    const engine = ValleyWorldEngine();
    final harvested = engine.apply(
      const ValleyWorldState(),
      actionId: 'cycle-harvest-1',
      action: ValleyActionType.harvest,
    );
    expect(
      () => engine.apply(
        harvested.state,
        actionId: 'cycle-harvest-2',
        action: ValleyActionType.harvest,
      ),
      throwsStateError,
    );

    final taxed = engine.apply(
      const ValleyWorldState(),
      actionId: 'cycle-tax-1',
      action: ValleyActionType.collectTax,
    );
    expect(
      () => engine.apply(
        taxed.state,
        actionId: 'cycle-tax-2',
        action: ValleyActionType.collectTax,
      ),
      throwsStateError,
    );
  });

  test('person identity and skill influence action output', () {
    const engine = ValleyWorldEngine();
    final result = engine.apply(
      const ValleyWorldState(actorId: 'governor_x', actorName: '林主事', actorSkill: 4),
      actionId: 'person-harvest',
      action: ValleyActionType.harvest,
      actorId: 'governor_x',
    );
    expect(result.actorId, 'governor_x');
    expect(result.state.fieldGrain, 60);
    expect(result.summary, contains('林主事'));
    expect(
      () => engine.apply(
        const ValleyWorldState(actorId: 'governor_x'),
        actionId: 'wrong-actor',
        action: ValleyActionType.harvest,
        actorId: 'intruder',
      ),
      throwsStateError,
    );
  });

  test('cannot trade before transport or store beyond capacity', () {
    const engine = ValleyWorldEngine();
    expect(
      () => engine.apply(
        const ValleyWorldState(),
        actionId: 'empty-market-trade',
        action: ValleyActionType.openTrade,
      ),
      throwsStateError,
    );
    expect(
      () => engine.apply(
        const ValleyWorldState(fieldGrain: 50, grain: 120),
        actionId: 'full-store',
        action: ValleyActionType.store,
      ),
      throwsStateError,
    );
  });

  test('neutral advance-day action progresses time at full energy without tutorial reward', () {
    const state = ValleyWorldState(actorEnergy: 10, tutorialStep: 2);
    final result = const ValleyWorldEngine().apply(
      state,
      actionId: 'neutral-day',
      action: ValleyActionType.advanceDay,
    );
    expect(result.state.day, 2);
    expect(result.state.actorEnergy, 10);
    expect(result.state.tutorialStep, 2);
    expect(result.deltas, isEmpty);
  });

  test('failed action does not consume energy or advance time', () {
    const engine = ValleyWorldEngine();
    const initial = ValleyWorldState();
    expect(
      () => engine.apply(
        initial,
        actionId: 'bad-relief',
        action: ValleyActionType.store,
      ),
      throwsStateError,
    );
    expect(initial.day, 1);
    expect(initial.actorEnergy, 10);
  });

  test('repository commits actor state ledger event and receipt once', () async {
    final first = await repository.settleValleyAction(
      actionId: 'unique-harvest',
      action: ValleyActionType.harvest,
    );
    final repeated = await repository.settleValleyAction(
      actionId: 'unique-harvest',
      action: ValleyActionType.harvest,
    );
    expect(repeated.state.toJson(), first.state.toJson());
    expect(repeated.actorId, first.actorId);
    expect((await repository.loadValleyWorldState()).day, 2);
    expect(await repository.loadValleyLedger(), hasLength(1));
    expect(await repository.loadValleyEvents(), hasLength(1));
    expect((await repository.loadValleyLedger()).single['actor_id'], 'governor_1');
  });

  test('same action id cannot be replayed as a different action', () async {
    await repository.settleValleyAction(
      actionId: 'collision-id',
      action: ValleyActionType.harvest,
    );
    await expectLater(
      repository.settleValleyAction(
        actionId: 'collision-id',
        action: ValleyActionType.store,
      ),
      throwsStateError,
    );
    expect((await repository.loadValleyWorldState()).day, 2);
    expect(await repository.loadValleyLedger(), hasLength(1));
  });

  test('failed repository action creates no ledger or event', () async {
    await repository.loadValleyWorldState();
    await expectLater(
      repository.settleValleyAction(
        actionId: 'bad-relief',
        action: ValleyActionType.store,
      ),
      throwsStateError,
    );
    expect((await repository.loadValleyWorldState()).day, 1);
    expect(await repository.loadValleyLedger(), isEmpty);
    expect(await repository.loadValleyEvents(), isEmpty);
  });

  test('schema v8 preserves legacy tables and adds integrated world transactions', () async {
    final db = await database.database;
    expect(await db.getVersion(), 8);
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
      'society_world_state',
      'society_day_receipts',
    ]));
    final columns = await db.rawQuery('PRAGMA table_info(world_resource_ledger)');
    expect(columns.map((row) => row['name']), contains('actor_id'));
  });
}
