import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wandao_changsheng/domain/core_game_repository.dart';
import 'package:wandao_changsheng/domain/game_database.dart';
import 'package:wandao_changsheng/domain/society_simulation.dart';
import 'package:wandao_changsheng/domain/valley_world_engine.dart';
import 'package:wandao_changsheng/domain/world_transaction_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GameDatabase database;
  late CoreGameRepository repository;
  setUpAll(() { sqfliteFfiInit(); databaseFactory = databaseFactoryFfi; });
  setUp(() {
    database = GameDatabase(testPath: inMemoryDatabasePath);
    repository = CoreGameRepository(database: database);
  });
  tearDown(() async => database.closeForTests());

  Future<void> seedValleyState(ValleyWorldState state) async {
    final db = await database.database;
    await db.insert('valley_world_state', {
      'world_id': state.worldId,
      'payload': jsonEncode(state.toJson()),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  test('distinct social roles cooperate across harvest storage transport and trade', () {
    const state = SocietyWorldState(day: 90,
      people: [
        SocietyPerson(id:'f',name:'农户甲',role:SocietyRole.farmer,skill:3),
        SocietyPerson(id:'c',name:'运输队甲',role:SocietyRole.carrier),
        SocietyPerson(id:'m',name:'商人甲',role:SocietyRole.merchant),
      ],
      households:[SocietyHousehold(id:'h',regionId:'a',grain:10,farmland:3)],
      regions:[
        SocietyRegion(id:'a',name:'上游',warehouse:0,capacity:100,transportCost:1),
        SocietyRegion(id:'b',name:'下游',warehouse:0,capacity:100,market:0,price:12),
      ],
      tasks:[
        SocietyTask(id:'01-harvest',action:SocietyAction.harvest,actorIds:['f'],
          regionId:'a',householdId:'h'),
        SocietyTask(id:'02-store',action:SocietyAction.store,actorIds:['f'],
          regionId:'a',householdId:'h'),
        SocietyTask(id:'03-transport',action:SocietyAction.transport,actorIds:['c'],
          regionId:'a',targetRegionId:'b',amount:20,routeCost:1),
        SocietyTask(id:'04-trade',action:SocietyAction.trade,actorIds:['m'],
          regionId:'b',amount:10),
      ]);
    final result=const SocietySimulationEngine().settleDay(state);
    final downstream=result.state.regions.firstWhere((r)=>r.id=='b');
    expect(downstream.market,10);
    expect(downstream.treasury,greaterThan(100));
    expect(result.state.day,91);
    expect(result.state.people.firstWhere((p)=>p.id=='f').experience,2);
    expect(result.state.people.where((p)=>p.id!='f').every((p)=>p.experience==1),isTrue);
    expect(result.state.completedTaskIds, containsAll(['01-harvest', '02-store', '03-transport', '04-trade']));
    expect(result.summaries.length, greaterThanOrEqualTo(4));
  });

  test('granary protection reduces seasonal warehouse spoilage', () {
    const engine = SocietySimulationEngine();
    const unprotected = SocietyWorldState(
      day: 1,
      regions: [
        SocietyRegion(id: 'plain', name: '平原', warehouse: 100, capacity: 200),
      ],
    );
    const protectedState = SocietyWorldState(
      day: 1,
      regions: [
        SocietyRegion(
          id: 'plain', name: '平原', warehouse: 100, capacity: 200,
          storageProtection: 1,
        ),
      ],
    );
    final plainGrain = engine.settleDay(unprotected).state.regions.single.warehouse;
    final protectedGrain = engine.settleDay(protectedState).state.regions.single.warehouse;
    expect(protectedGrain, 100);
    expect(plainGrain, 99);
  });

  test('household rations reduce stocks and persistent shortage harms population', () {
    const state=SocietyWorldState(day:10,
      households:[SocietyHousehold(id:'poor',regionId:'r',population:9,grain:0)],
      regions:[SocietyRegion(id:'r',name:'河谷',warehouse:0)]);
    final next=const SocietySimulationEngine().settleDay(state).state;
    expect(next.households.single.population,6);
    expect(next.households.single.grain,0);
  });

  test('season and weather are deterministic and affect harvest yield', () {
    const engine=SocietySimulationEngine();
    const person=SocietyPerson(id:'f',name:'农户',role:SocietyRole.farmer,skill:2);
    const home=SocietyHousehold(id:'h',regionId:'r',grain:100,farmland:2);
    SocietyWorldState make(int seed)=>SocietyWorldState(day:90,weatherSeed:seed,
      people:[person],households:[home],regions:[SocietyRegion(id:'r',name:'河谷')],
      tasks:[const SocietyTask(id:'harvest',action:SocietyAction.harvest,
        actorIds:['f'],regionId:'r',householdId:'h')]);
    final a=engine.settleDay(make(17)).state.households.single.grain;
    final b=engine.settleDay(make(18)).state.households.single.grain;
    expect(a,greaterThan(100));
    expect(b,greaterThan(100));
    expect(engine.settleDay(make(17)).state.households.single.grain,a);
  });

  test('tax ledger formula reflects land area tax rate and administration cost', () {
    const state=SocietyWorldState(day:100,
      people:[SocietyPerson(id:'o',name:'吏员',role:SocietyRole.official)],
      households:[SocietyHousehold(id:'h',regionId:'r',grain:50,farmland:10,taxRate:20)],
      regions:[SocietyRegion(id:'r',name:'河谷',warehouse:0,capacity:100)],
      taxCost:3,
      tasks:[SocietyTask(id:'tax',action:SocietyAction.assessTax,actorIds:['o'],
        regionId:'r',householdId:'h')]);
    final next=const SocietySimulationEngine().settleDay(state).state;
    expect(next.regions.single.warehouse,13);
    expect(next.regions.single.treasury,93);
    expect(next.households.single.grain,25);
  });

  test('multi-person task shares experience and levels up with repeated work', () {
    const state=SocietyWorldState(day:90,
      people:[
        SocietyPerson(id:'f1',name:'农户甲',role:SocietyRole.farmer,experience:9),
        SocietyPerson(id:'f2',name:'农户乙',role:SocietyRole.farmer),
      ],
      households:[SocietyHousehold(id:'h',regionId:'r',farmland:2)],
      regions:[SocietyRegion(id:'r',name:'河谷')],
      tasks:[SocietyTask(id:'team',action:SocietyAction.harvest,
        actorIds:['f1','f2'],regionId:'r',householdId:'h')]);
    final next=const SocietySimulationEngine().settleDay(state).state;
    final lead=next.people.firstWhere((p)=>p.id=='f1');
    expect(lead.experience,10);
    expect(lead.level,2);
    expect(lead.skill,2);
    expect(next.people.firstWhere((p)=>p.id=='f2').experience,1);
  });

  test('daily settlement is atomic and idempotent; schema v8 exists', () async {
    const initial=SocietyWorldState(day:90,
      households:[SocietyHousehold(id:'h',regionId:'r')],
      regions:[SocietyRegion(id:'r',name:'河谷')]);
    final first=await repository.settleSocietyDay(
      settlementId:'day-90',initialState:initial);
    final replay=await repository.settleSocietyDay(
      settlementId:'day-90',initialState:initial);
    expect(replay.state.toJson(),first.state.toJson());
    expect((await repository.loadSocietyWorldState()).day,91);
    final db=await database.database;
    expect(await db.getVersion(),8);
    final tables=await db.rawQuery("SELECT name FROM sqlite_master WHERE type='table'");
    expect(tables.map((r)=>r['name']),containsAll(['society_world_state','society_day_receipts','world_tick_receipts','integrated_world_state','integrated_world_tick_receipts']));
  });


  test('world tick commits both domains atomically and replays idempotently', () async {
    const initial = SocietyWorldState(day: 1,
      households: [SocietyHousehold(id: 'h', regionId: 'river', grain: 20)],
      regions: [SocietyRegion(id: 'river', name: '河谷')]);
    final initialIntegrated = IntegratedWorldState(
      society: initial,
      land: const [
        WorldLandParcel(
          id: 'field-h', regionId: 'river', area: 2, quality: 80,
          ownerId: 'h', use: WorldLandUse.farmland,
        ),
      ],
      stocks: const [
        WorldResourceStock(regionId: 'river', items: {'timber': 20, 'stone': 20}),
      ],
      health: const [
        WorldHealthRecord(householdId: 'h', diseaseBurden: 10, sanitation: 60),
      ],
    );
    final first = await repository.settleWorldTick(
      tickId: 'world-tick-1',
      action: ValleyActionType.harvest,
      initialSocietyState: initial,
      initialIntegratedState: initialIntegrated,
    );
    expect(first.valley.state.day, 2);
    expect(first.society.state.day, 2);
    expect(first.integrated, isNotNull);
    expect(first.integrated!.society.day, 2);
    expect(first.integrated!.land.single.quality, 80);
    expect(first.integrated!.health.single.householdId, 'h');

    final replay = await repository.settleWorldTick(
      tickId: 'world-tick-1',
      action: ValleyActionType.harvest,
      initialSocietyState: initial,
    );
    expect(replay.valley.state.toJson(), first.valley.state.toJson());
    expect(replay.society.state.toJson(), first.society.state.toJson());
    expect(replay.ledger.length, first.ledger.length);
    expect(replay.events.length, first.events.length);
    expect(replay.integrated!.toJson(), first.integrated!.toJson());
    expect((await repository.loadValleyWorldState()).day, 2);
    expect((await repository.loadSocietyWorldState()).day, 2);
  });

  test('legacy coupling migration consolidates old stocks once without losing households', () async {
    await seedValleyState(const ValleyWorldState(
      day: 1,
      fieldGrain: 3,
      grain: 30,
      marketGrain: 5,
      treasury: 50,
      granaryCapacity: 100,
      grainPrice: 12,
      population: 100,
      farmland: 5,
      order: 40,
      lastHarvestDay: 1,
      lastTaxDay: 1,
    ));
    await repository.saveSocietyWorldState(const SocietyWorldState(
      day: 1,
      households: [
        SocietyHousehold(id: 'legacy', regionId: 'river', population: 10,
          grain: 1000, farmland: 2),
      ],
      regions: [
        SocietyRegion(id: 'river', name: '河谷州', warehouse: 20,
          capacity: 80, market: 7, treasury: 70, price: 14),
      ],
    ));
    final first = await repository.settleWorldTick(
      tickId: 'legacy-coupling-migration',
      action: ValleyActionType.advanceDay,
      initialSocietyState: const SocietyWorldState(),
    );
    final region = first.society.state.regions.single;
    final household = first.society.state.households.single;
    expect(first.society.state.couplingVersion, SocietyValleyCoupler.currentCouplingVersion);
    expect(region.warehouse, 50);
    expect(region.capacity, 180);
    expect(region.market, 12);
    expect(region.treasury, 120);
    expect(region.fieldGrain, 3);
    expect(region.order, 39);
    expect(region.price, 13);
    expect(household.population, 100);
    expect(household.farmland, 5);
    expect(household.lastHarvestDay, 1);
    expect(household.lastTaxDay, 1);

    final second = await repository.settleWorldTick(
      tickId: 'legacy-coupling-second-tick',
      action: ValleyActionType.advanceDay,
      initialSocietyState: first.society.state,
    );
    expect(second.society.state.regions.single.warehouse, 50);
    expect(second.society.state.regions.single.capacity, 180);
  });

  test('world tick reconciles legacy date drift in either direction atomically', () async {
    await repository.saveValleyWorldState(const ValleyWorldState(day: 5));
    await repository.saveSocietyWorldState(const SocietyWorldState(
      day: 2,
      households: [
        SocietyHousehold(id: 'h', regionId: 'river', population: 10, grain: 1000, farmland: 2),
      ],
      regions: [
        SocietyRegion(id: 'river', name: '河谷州', warehouse: 20, capacity: 100),
      ],
    ));
    final caughtUpSociety = await repository.settleWorldTick(
      tickId: 'date-drift-social-behind',
      action: ValleyActionType.harvest,
      initialSocietyState: const SocietyWorldState(),
    );
    expect(caughtUpSociety.valley.state.day, 6);
    expect(caughtUpSociety.society.state.day, 6);

    await repository.saveSocietyWorldState(const SocietyWorldState(
      day: 8,
      couplingVersion: SocietyValleyCoupler.currentCouplingVersion,
      households: [
        SocietyHousehold(id: 'h', regionId: 'river', population: 10, grain: 1000, farmland: 2),
      ],
      regions: [
        SocietyRegion(id: 'river', name: '河谷州', warehouse: 20, capacity: 100),
      ],
    ));
    final caughtUpValley = await repository.settleWorldTick(
      tickId: 'date-drift-valley-behind',
      action: ValleyActionType.advanceDay,
      initialSocietyState: const SocietyWorldState(),
    );
    expect(caughtUpValley.valley.state.day, 9);
    expect(caughtUpValley.society.state.day, 9);
  });

  test('society market decisions flow back into the valley world projection', () async {
    const initial = SocietyWorldState(day: 1,
      people: [
        SocietyPerson(id: 'merchant', name: '行商', role: SocietyRole.merchant, skill: 2),
      ],
      households: [
        SocietyHousehold(id: 'h', regionId: 'river', population: 10, grain: 100, farmland: 2),
      ],
      regions: [
        SocietyRegion(id: 'river', name: '河谷州', warehouse: 20,
          capacity: 100, market: 10, treasury: 100, price: 12),
      ],
      tasks: [
        SocietyTask(id: 'sell', action: SocietyAction.trade,
          actorIds: ['merchant'], regionId: 'river', amount: 5),
      ]);
    final result = await repository.settleWorldTick(
      tickId: 'coupled-market-tick',
      action: ValleyActionType.harvest,
      initialSocietyState: initial,
    );
    final region = result.society.state.regions.single;
    expect(region.market, 5);
    expect(region.treasury, greaterThan(100));
    expect(result.valley.state.marketGrain, region.market);
    expect(result.valley.state.treasury, region.treasury);
    expect(result.valley.state.grain, region.warehouse);
    final ledger = await repository.loadValleyLedger();
    expect(ledger.any((row) => row['action_id'] == 'coupled-market-tick' && row['resource'] == 'society:region:river:market' && row['delta'] == -5), isTrue);
    expect(result.valley.state.population, 10);
    expect(result.valley.state.farmland, 2);
  });

  test('valley transport action changes the shared society regional inventory', () async {
    const initial = SocietyWorldState(day: 1,
      households: [
        SocietyHousehold(id: 'h', regionId: 'river', population: 10, grain: 100, farmland: 2),
      ],
      regions: [
        SocietyRegion(id: 'river', name: '河谷州', warehouse: 20,
          capacity: 100, market: 0, treasury: 100, price: 10),
      ]);
    final result = await repository.settleWorldTick(
      tickId: 'coupled-transport-tick',
      action: ValleyActionType.transport,
      initialSocietyState: initial,
    );
    final region = result.society.state.regions.single;
    expect(region.warehouse, 0);
    expect(region.market, 20);
    expect(region.treasury, 98);
    expect(result.valley.state.marketGrain, region.market);
    expect(result.valley.state.treasury, region.treasury);
  });

  test('valley tax action removes household grain and updates shared regional order', () async {
    const initial = SocietyWorldState(day: 1,
      households: [
        SocietyHousehold(id: 'a', regionId: 'river', population: 60, grain: 240, farmland: 3),
        SocietyHousehold(id: 'b', regionId: 'river', population: 40, grain: 160, farmland: 2),
      ],
      regions: [
        SocietyRegion(id: 'river', name: '河谷州', warehouse: 20,
          capacity: 200, treasury: 80, order: 60),
      ]);
    final result = await repository.settleWorldTick(
      tickId: 'coupled-tax-tick',
      action: ValleyActionType.collectTax,
      initialSocietyState: initial,
    );
    final region = result.society.state.regions.single;
    final households = result.society.state.households;
    expect(region.warehouse, 25);
    expect(region.order, 59);
    expect(households.firstWhere((h) => h.id == 'a').grain, 177);
    expect(households.firstWhere((h) => h.id == 'b').grain, 118);
    final ledger = await repository.loadValleyLedger();
    expect(ledger.any((row) => row['action_id'] == 'coupled-tax-tick' && row['resource'] == 'society:household:a:grain' && row['delta'] == -60), isTrue);
    expect(ledger.any((row) => row['action_id'] == 'coupled-tax-tick' && row['resource'] == 'society:household:a:grain:action' && row['delta'] == -3), isTrue);
    expect(result.valley.state.grain, region.warehouse);
    expect(result.valley.state.order, region.order);
  });

  test('valley relief action transfers public grain into household rations', () async {
    const initial = SocietyWorldState(day: 1,
      households: [
        SocietyHousehold(id: 'h', regionId: 'river', population: 10, grain: 100, farmland: 2),
      ],
      regions: [
        SocietyRegion(id: 'river', name: '河谷州', warehouse: 20,
          capacity: 100, treasury: 100, order: 60),
      ]);
    final result = await repository.settleWorldTick(
      tickId: 'coupled-relief-tick',
      action: ValleyActionType.relief,
      initialSocietyState: initial,
    );
    final region = result.society.state.regions.single;
    expect(region.warehouse, 10);
    expect(region.treasury, 85);
    expect(region.order, 70);
    expect(result.society.state.households.single.grain, 100);
    final ledger = await repository.loadValleyLedger();
    expect(ledger.any((row) => row['action_id'] == 'coupled-relief-tick' && row['resource'] == 'society:household:h:grain:action' && row['delta'] == 10), isTrue);
    expect(ledger.any((row) => row['action_id'] == 'coupled-relief-tick' && row['resource'] == 'society:household:h:grain' && row['delta'] == -10), isTrue);
    expect(result.valley.state.order, region.order);
  });

  test('regional harvest blocks a second household harvest in the same shared cycle', () async {
    const initial = SocietyWorldState(day: 1,
      people: [
        SocietyPerson(id: 'farmer', name: '农户', role: SocietyRole.farmer, skill: 2),
      ],
      households: [
        SocietyHousehold(id: 'h', regionId: 'river', population: 10, grain: 100, farmland: 2),
      ],
      regions: [
        SocietyRegion(id: 'river', name: '河谷州', warehouse: 20, capacity: 100),
      ],
      tasks: [
        SocietyTask(id: 'household-harvest', action: SocietyAction.harvest,
          actorIds: ['farmer'], regionId: 'river', householdId: 'h'),
      ]);
    final result = await repository.settleWorldTick(
      tickId: 'shared-harvest-cycle',
      action: ValleyActionType.harvest,
      initialSocietyState: initial,
    );
    expect(result.valley.state.fieldGrain, greaterThan(0));
    expect(result.society.state.households.single.lastHarvestDay, 1);
    expect(result.society.state.households.single.grain, 90);
    expect(result.society.state.tasks.single.id, 'household-harvest');
  });

  test('household harvest blocks regional harvest on the next world tick', () async {
    const initial = SocietyWorldState(day: 1,
      people: [
        SocietyPerson(id: 'farmer', name: '农户', role: SocietyRole.farmer, skill: 2),
      ],
      households: [
        SocietyHousehold(id: 'h', regionId: 'river', population: 10, grain: 100, farmland: 2),
      ],
      regions: [
        SocietyRegion(id: 'river', name: '河谷州', warehouse: 20, capacity: 100),
      ],
      tasks: [
        SocietyTask(id: 'household-harvest', action: SocietyAction.harvest,
          actorIds: ['farmer'], regionId: 'river', householdId: 'h'),
      ]);
    final first = await repository.settleWorldTick(
      tickId: 'household-first-harvest',
      action: ValleyActionType.advanceDay,
      initialSocietyState: initial,
    );
    expect(first.valley.state.lastHarvestDay, 1);
    await expectLater(
      repository.settleWorldTick(
        tickId: 'regional-second-harvest',
        action: ValleyActionType.harvest,
        initialSocietyState: first.society.state,
      ),
      throwsA(isA<StateError>()),
    );
    expect((await repository.loadValleyWorldState()).day, 2);
  });

  test('regional tax collection blocks duplicate household tax assessment', () async {
    const initial = SocietyWorldState(day: 1,
      people: [
        SocietyPerson(id: 'official', name: '书吏', role: SocietyRole.official),
      ],
      households: [
        SocietyHousehold(id: 'h', regionId: 'river', population: 10, grain: 100, farmland: 2),
      ],
      regions: [
        SocietyRegion(id: 'river', name: '河谷州', warehouse: 20, capacity: 100, treasury: 100),
      ],
      tasks: [
        SocietyTask(id: 'household-tax', action: SocietyAction.assessTax,
          actorIds: ['official'], regionId: 'river', householdId: 'h'),
      ]);
    final result = await repository.settleWorldTick(
      tickId: 'shared-tax-cycle',
      action: ValleyActionType.collectTax,
      initialSocietyState: initial,
    );
    expect(result.society.state.households.single.lastTaxDay, 1);
    expect(result.society.state.tasks.single.id, 'household-tax');
    expect(result.valley.state.lastTaxDay, 1);
  });

  test('household tax assessment blocks regional tax collection on the next tick', () async {
    const initial = SocietyWorldState(day: 1,
      people: [
        SocietyPerson(id: 'official', name: '书吏', role: SocietyRole.official),
      ],
      households: [
        SocietyHousehold(id: 'h', regionId: 'river', population: 10, grain: 100, farmland: 2),
      ],
      regions: [
        SocietyRegion(id: 'river', name: '河谷州', warehouse: 20, capacity: 100, treasury: 100),
      ],
      tasks: [
        SocietyTask(id: 'household-tax', action: SocietyAction.assessTax,
          actorIds: ['official'], regionId: 'river', householdId: 'h'),
      ]);
    final first = await repository.settleWorldTick(
      tickId: 'household-first-tax',
      action: ValleyActionType.advanceDay,
      initialSocietyState: initial,
    );
    expect(first.valley.state.lastTaxDay, 1);
    await expectLater(
      repository.settleWorldTick(
        tickId: 'regional-second-tax',
        action: ValleyActionType.collectTax,
        initialSocietyState: first.society.state,
      ),
      throwsA(isA<StateError>()),
    );
    expect((await repository.loadValleyWorldState()).day, 2);
  });

  test('world tick rolls back both domains when final receipt write fails', () async {
    final db = await database.database;
    await db.execute('''
      CREATE TRIGGER reject_world_tick_receipt
      BEFORE INSERT ON world_tick_receipts
      BEGIN
        SELECT RAISE(ABORT, 'forced receipt failure');
      END
    ''');
    const initial = SocietyWorldState(day: 1,
      households: [SocietyHousehold(id: 'h', regionId: 'river', grain: 20)],
      regions: [SocietyRegion(id: 'river', name: '河谷')]);
    await expectLater(
      repository.settleWorldTick(
        tickId: 'world-tick-fail',
        action: ValleyActionType.harvest,
        initialSocietyState: initial,
      ),
      throwsA(anything),
    );
    expect((await repository.loadValleyWorldState()).day, 1);
    expect((await repository.loadSocietyWorldState()).day, 1);
    expect(await db.query('world_action_receipts'), isEmpty);
    expect(await db.query('society_day_receipts'), isEmpty);
    expect(await db.query('world_resource_ledger'), isEmpty);
    expect(await db.query('world_events'), isEmpty);
  });

  test('task planner assigns required roles and balances toward available energy', () {
    const state=SocietyWorldState(people:[
      SocietyPerson(id:'f1',name:'农户甲',role:SocietyRole.farmer,energy:2),
      SocietyPerson(id:'f2',name:'农户乙',role:SocietyRole.farmer,energy:9,skill:3),
      SocietyPerson(id:'c',name:'运输队',role:SocietyRole.carrier),
    ]);
    final task=const SocietyTaskPlanner().assign(state:state,taskId:'team',
      action:SocietyAction.transport,regionId:'river',
      crew:{SocietyRole.farmer:1,SocietyRole.carrier:1});
    expect(task?.actorIds,['f2','c']);
    final impossible=const SocietyTaskPlanner().assign(state:state,taskId:'x',
      action:SocietyAction.harvest,regionId:'river',
      crew:{SocietyRole.official:1});
    expect(impossible,isNull);
  });

  test('tasks blocked by missing stock remain queued for a later day', () {
    const state=SocietyWorldState(
      people:[SocietyPerson(id:'c',name:'运输队',role:SocietyRole.carrier)],
      regions:[SocietyRegion(id:'r',name:'河谷',warehouse:0)],
      tasks:[SocietyTask(id:'later',action:SocietyAction.transport,
        actorIds:['c'],regionId:'r',targetRegionId:'b',amount:5,routeCost:1)]);
    final next=const SocietySimulationEngine().settleDay(state).state;
    expect(next.tasks,hasLength(1));
    expect(next.tasks.single.id,'later');
  });


  test('merchant competition changes sale proceeds and local market price', () {
    const state = SocietyWorldState(day: 10,
      people: [
        SocietyPerson(id: 'm1', name: '商人甲', role: SocietyRole.merchant, skill: 1),
        SocietyPerson(id: 'm2', name: '商人乙', role: SocietyRole.merchant, skill: 5),
      ],
      regions: [
        SocietyRegion(id: 'r', name: '河谷', market: 30, price: 12, competition: 3),
      ],
      tasks: [
        SocietyTask(id: 'sell-a', action: SocietyAction.trade, actorIds: ['m1'], regionId: 'r', amount: 10),
        SocietyTask(id: 'sell-b', action: SocietyAction.trade, actorIds: ['m2'], regionId: 'r', amount: 10),
      ]);
    final next = const SocietySimulationEngine().settleDay(state).state;
    expect(next.regions.single.market, 10);
    expect(next.regions.single.treasury, greaterThan(100));
    expect(next.regions.single.price, lessThan(12));
  });

  test('priority and dependencies order cooperative tasks across days', () {
    const state = SocietyWorldState(day: 90,
      people: [SocietyPerson(id: 'f', name: '农户', role: SocietyRole.farmer)],
      households: [SocietyHousehold(id: 'h', regionId: 'r', farmland: 2)],
      regions: [SocietyRegion(id: 'r', name: '河谷')],
      tasks: [
        SocietyTask(id: 'store', action: SocietyAction.store, actorIds: ['f'],
          regionId: 'r', householdId: 'h', priority: 99, dependsOn: ['harvest']),
        SocietyTask(id: 'harvest', action: SocietyAction.harvest, actorIds: ['f'],
          regionId: 'r', householdId: 'h', priority: 1),
      ]);
    final first = const SocietySimulationEngine().settleDay(state).state;
    expect(first.completedTaskIds, contains('harvest'));
    expect(first.tasks.single.id, 'store');
    final second = const SocietySimulationEngine().settleDay(first).state;
    expect(second.completedTaskIds, containsAll(['harvest', 'store']));
    expect(second.tasks, isEmpty);
  });

  test('task dependency graph rejects direct and indirect cycles before settlement', () async {
    const cyclic = SocietyWorldState(
      tasks: [
        SocietyTask(id: 'a', action: SocietyAction.rest, actorIds: ['p'],
          regionId: 'r', dependsOn: ['b']),
        SocietyTask(id: 'b', action: SocietyAction.rest, actorIds: ['p'],
          regionId: 'r', dependsOn: ['a']),
      ],
    );
    expect(
      () => const SocietySimulationEngine().settleDay(cyclic),
      throwsA(isA<StateError>()),
    );
    await expectLater(
      repository.saveSocietyWorldState(cyclic),
      throwsA(isA<StateError>()),
    );
  });

  test('migration, household division and land transfer alter ownership and population distribution', () {
    const state = SocietyWorldState(
      people: [SocietyPerson(id: 'o', name: '官吏', role: SocietyRole.official, householdId: 'h')],
      households: [
        SocietyHousehold(id: 'a', regionId: 'river', population: 10, grain: 40, farmland: 8, ownerId: 'clan-a'),
        SocietyHousehold(id: 'b', regionId: 'harbor', population: 3, grain: 10, farmland: 1, ownerId: 'clan-b'),
      ],
      regions: [
        SocietyRegion(id: 'river', name: '河谷'),
        SocietyRegion(id: 'harbor', name: '东港'),
      ],
      tasks: [
        SocietyTask(id: 'move', action: SocietyAction.migrate, actorIds: ['o'], regionId: 'river', householdId: 'a', targetRegionId: 'harbor', routeCost: 1),
        SocietyTask(id: 'split', action: SocietyAction.splitHousehold, actorIds: ['o'], regionId: 'harbor', householdId: 'a', amount: 3, priority: 1),
        SocietyTask(id: 'land', action: SocietyAction.transferLand, actorIds: ['o'], regionId: 'harbor', householdId: 'a', targetRegionId: 'b', amount: 2, priority: 2),
      ]);
    final next = const SocietySimulationEngine().settleDay(state).state;
    expect(next.households.firstWhere((h) => h.id == 'a').regionId, 'harbor');
    expect(next.households.firstWhere((h) => h.id == 'a').farmland, 6);
    expect(next.households.firstWhere((h) => h.id == 'b').farmland, 3);
    expect(next.households.any((h) => h.id == 'split'), isTrue);
  });

  test('long-running drought and fiscal stress remain bounded and deterministic', () {
    const engine = SocietySimulationEngine();
    var state = SocietyWorldState(day: 1, weatherSeed: 3, taxCost: 20,
      people: [
        SocietyPerson(id: 'f', name: '农户', role: SocietyRole.farmer),
        SocietyPerson(id: 'o', name: '官吏', role: SocietyRole.official),
      ],
      households: [
        SocietyHousehold(id: 'h', regionId: 'r', population: 12, grain: 12, farmland: 2, taxRate: 40),
      ],
      regions: [
        SocietyRegion(id: 'r', name: '旱区', warehouse: 0, capacity: 30, market: 0, treasury: 0),
      ]);
    for (var i = 0; i < 720; i++) {
      state = engine.settleDay(state).state;
      expect(state.day, i + 2);
      expect(state.households.every((h) => h.population >= 0 && h.grain >= 0 && h.farmland >= 0), isTrue);
      expect(state.households.every((h) => h.childCount + h.adultCount + h.elderCount == h.population), isTrue);
      expect(state.regions.every((r) => r.warehouse >= 0 && r.market >= 0 && r.treasury >= 0 && r.price >= 1), isTrue);
    }
    expect(state.day, 721);
  });


  test('annual aging moves cohorts and migration preserves household land title', () {
    const state = SocietyWorldState(day: 360,
      households: [
        SocietyHousehold(id: 'h', regionId: 'river', population: 100, grain: 200,
          farmland: 4, ownerId: 'clan-x', childCount: 40, adultCount: 50, elderCount: 10),
      ],
      regions: [
        SocietyRegion(id: 'river', name: '河谷'),
        SocietyRegion(id: 'harbor', name: '东港'),
      ],
      people: [SocietyPerson(id: 'o', name: '官吏', role: SocietyRole.official, householdId: 'h')],
      tasks: [
        SocietyTask(id: 'move', action: SocietyAction.migrate, actorIds: ['o'],
          regionId: 'river', householdId: 'h', targetRegionId: 'harbor', routeCost: 1),
      ]);
    final next = const SocietySimulationEngine().settleDay(state).state;
    final home = next.households.single;
    expect(home.regionId, 'harbor');
    expect(home.ownerId, 'clan-x');
    expect(home.ageYears, 31);
    expect(home.childCount, lessThan(40));
    expect(home.elderCount, greaterThan(10));
    expect(home.grain, 100);
    expect(next.people.single.regionId, 'harbor');
  });

  test('relief requires both public grain and treasury, preventing fiscal overdraw', () {
    const state = SocietyWorldState(
      people: [SocietyPerson(id: 'o', name: '官吏', role: SocietyRole.official)],
      households: [SocietyHousehold(id: 'h', regionId: 'r', population: 8, grain: 0)],
      regions: [SocietyRegion(id: 'r', name: '河谷', warehouse: 20, treasury: 3)],
      tasks: [SocietyTask(id: 'relief', action: SocietyAction.relief,
        actorIds: ['o'], regionId: 'r', householdId: 'h')]);
    final next = const SocietySimulationEngine().settleDay(state).state;
    expect(next.regions.single.warehouse, 19);
    expect(next.regions.single.treasury, 1);
    expect(next.tasks, isEmpty);
    expect(next.households.single.population, 5);
  });

  test('agriculture skill raises harvest yield while preserving the seasonal cycle', () {
    final farmer = const SocietyPerson(
      id: 'farmer', name: '农户', role: SocietyRole.farmer,
    ).allocateSkills({SocietySkill.agriculture.name: 4});
    const base = SocietyWorldState(
      day: 90,
      people: [SocietyPerson(id: 'base', name: '农户', role: SocietyRole.farmer)],
      households: [
        SocietyHousehold(id: 'h', regionId: 'river', population: 10, grain: 100, farmland: 2),
      ],
      regions: [SocietyRegion(id: 'river', name: '河谷')],
      tasks: [
        SocietyTask(id: 'harvest', action: SocietyAction.harvest,
          actorIds: ['base'], regionId: 'river', householdId: 'h'),
      ],
    );
    final skilled = SocietyWorldState(
      day: base.day,
      people: [farmer],
      households: base.households,
      regions: base.regions,
      tasks: [
        SocietyTask(id: 'harvest', action: SocietyAction.harvest,
          actorIds: ['farmer'], regionId: 'river', householdId: 'h'),
      ],
    );
    final baseResult = const SocietySimulationEngine().settleDay(base).state;
    final skilledResult = const SocietySimulationEngine().settleDay(skilled).state;
    expect(
      skilledResult.households.single.grain,
      greaterThan(baseResult.households.single.grain),
    );
  });

  test('commerce skill changes trade price and treasury income', () {
    final merchant = const SocietyPerson(
      id: 'merchant', name: '商人', role: SocietyRole.merchant,
    ).allocateSkills({SocietySkill.commerce.name: 4});
    const state = SocietyWorldState(
      people: [],
      regions: [SocietyRegion(id: 'river', name: '河谷', market: 10, price: 10)],
    );
    final result = const SocietySimulationEngine().settleDay(
      SocietyWorldState(
        people: [merchant],
        regions: state.regions,
        tasks: [
          SocietyTask(id: 'trade', action: SocietyAction.trade,
            actorIds: ['merchant'], regionId: 'river', amount: 10),
        ],
      ),
    ).state;
    expect(result.regions.single.treasury, greaterThan(100));
  });

  test('manual skill allocation is bounded by earned character growth points', () {
    const person = SocietyPerson(id: 'p', name: '学徒', role: SocietyRole.farmer);
    final configured = person.allocateSkills({
      SocietySkill.agriculture.name: 3,
      SocietySkill.construction.name: 2,
    });
    expect(configured.allocatedSkillPoints, 5);
    expect(configured.skillRank(SocietySkill.agriculture), 3);
    expect(
      () => person.allocateSkills({
        SocietySkill.agriculture.name: 4,
        SocietySkill.construction.name: 2,
      }),
      throwsA(isA<StateError>()),
    );
    expect(
      () => person.allocateSkills({'alchemy': 1}),
      throwsA(isA<StateError>()),
    );
  });

  test('mentor training improves a chosen skill and consumes treasury and energy', () {
    final mentor = const SocietyPerson(
      id: 'mentor', name: '师傅', role: SocietyRole.official,
    ).allocateSkills({SocietySkill.agriculture.name: 5});
    const learner = SocietyPerson(id: 'learner', name: '学徒', role: SocietyRole.farmer);
    const state = SocietyWorldState(
      people: [],
      regions: [SocietyRegion(id: 'river', name: '河谷', treasury: 20)],
    );
    final trainingState = SocietyWorldState(
      people: [mentor, learner],
      regions: state.regions,
      tasks: [
        SocietyTask(
          id: 'training-1',
          action: SocietyAction.trainSkill,
          actorIds: ['mentor', 'learner'],
          regionId: 'river',
          trainingSkill: SocietySkill.agriculture,
        ),
      ],
    );
    final result = const SocietySimulationEngine().settleDay(trainingState).state;
    final trained = result.people.firstWhere((person) => person.id == 'learner');
    expect(trained.skillRank(SocietySkill.agriculture), 1);
    expect(trained.energy, 8);
    expect(result.regions.single.treasury, 15);
    expect(result.completedTaskIds, contains('training-1'));
  });

  test('state JSON round trip preserves actors, land books, regions and tasks', () {
    const state=SocietyWorldState(
      people:[SocietyPerson(id:'m',name:'商人',role:SocietyRole.merchant)],
      households:[SocietyHousehold(id:'h',regionId:'r',farmland:7,taxRate:15)],
      regions:[SocietyRegion(id:'r',name:'河谷',price:13)],
      tasks:[SocietyTask(id:'t',action:SocietyAction.trade,actorIds:['m'],regionId:'r')]);
    final decoded=SocietyWorldState.fromJson(state.toJson());
    expect(decoded.toJson(),state.toJson());
    final skilled = SocietyPerson(id: 'skilled', name: '匠人', role: SocietyRole.farmer)
        .allocateSkills({SocietySkill.construction.name: 4});
    expect(SocietyPerson.fromJson(skilled.toJson()).toJson(), skilled.toJson());
  });
}
