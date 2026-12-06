import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wandao_changsheng/domain/core_game_repository.dart';
import 'package:wandao_changsheng/domain/game_database.dart';
import 'package:wandao_changsheng/domain/society_construction.dart';
import 'package:wandao_changsheng/domain/society_simulation.dart';
import 'package:wandao_changsheng/domain/world_transaction_engine.dart';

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

  test('integrated tick persists state, resource ledger and idempotent receipt', () async {
    final builder = const SocietyPerson(
      id: 'builder', name: '工匠', role: SocietyRole.official,
    ).allocateSkills({SocietySkill.construction.name: 3});
    final initial = IntegratedWorldState(
      society: SocietyWorldState(
        people: [
          builder,
          const SocietyPerson(id: 'worker-2', name: '劳工乙', role: SocietyRole.farmer),
          const SocietyPerson(id: 'worker-3', name: '劳工丙', role: SocietyRole.carrier),
        ],
        regions: const [SocietyRegion(id: 'river', name: '河谷', treasury: 100)],
      ),
      land: const [
        WorldLandParcel(
          id: 'site', regionId: 'river', area: 10, quality: 70,
          ownerId: 'player', use: WorldLandUse.wilderness,
        ),
      ],
      stocks: const [
        WorldResourceStock(regionId: 'river', items: {'timber': 20, 'stone': 10}),
      ],
    );
    const intents = [
      WorldIntent(
        id: 'start-granary',
        type: WorldIntentType.startConstruction,
        regionId: 'river',
        requesterId: 'player',
        actorIds: ['builder', 'worker-2', 'worker-3'],
        projectId: 'granary-project',
        parcelId: 'site',
        buildingType: SocietyBuildingType.granary,
      ),
    ];

    final first = await repository.executeIntegratedWorldTick(
      tickId: 'tick-001',
      worldId: 'integration-test',
      initialState: initial,
      intents: intents,
      advanceDay: false,
    );
    expect(first.state.projects.single.id, 'granary-project');
    expect(first.state.society.regions.single.treasury, 90);
    expect(first.state.stocks.single.items['timber'], 0);

    final replay = await repository.executeIntegratedWorldTick(
      tickId: 'tick-001',
      worldId: 'integration-test',
      initialState: const IntegratedWorldState(society: SocietyWorldState()),
      intents: const [],
      advanceDay: false,
    );
    expect(replay.state.toJson(), first.state.toJson());

    final loaded = await repository.loadIntegratedWorldState(worldId: 'integration-test');
    expect(loaded.toJson(), first.state.toJson());

    final db = await database.database;
    final ledger = await db.query(
      'world_resource_ledger',
      where: 'world_id = ?',
      whereArgs: ['integration-test'],
    );
    expect(ledger, isNotEmpty);
    final receipts = await db.query(
      'integrated_world_tick_receipts',
      where: 'world_id = ?',
      whereArgs: ['integration-test'],
    );
    expect(receipts, hasLength(1));
  });

  test('failed integrated transaction writes neither state nor receipt', () async {
    const initial = IntegratedWorldState(
      society: SocietyWorldState(
        regions: [SocietyRegion(id: 'river', name: '河谷')],
      ),
      land: [
        WorldLandParcel(
          id: 'plot', regionId: 'river', area: 2, quality: 80,
          ownerId: 'player',
        ),
      ],
    );
    expect(
      () => repository.executeIntegratedWorldTick(
        tickId: 'tick-failed',
        worldId: 'failed-test',
        initialState: initial,
        advanceDay: false,
        intents: const [
          WorldIntent(
            id: 'invalid-transfer',
            type: WorldIntentType.transferLand,
            regionId: 'river',
            requesterId: 'someone-else',
            parcelId: 'plot',
            targetOwnerId: 'new-owner',
          ),
        ],
      ),
      throwsA(isA<StateError>()),
    );
    final db = await database.database;
    expect(await db.query('integrated_world_state'), isEmpty);
    expect(await db.query('integrated_world_tick_receipts'), isEmpty);
  });
}
