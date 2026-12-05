import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/society_construction.dart';
import 'package:wandao_changsheng/domain/society_simulation.dart';
import 'package:wandao_changsheng/domain/world_map.dart';
import 'package:wandao_changsheng/domain/world_transaction_engine.dart';

void main() {
  const map = WorldMapState(
    width: 100,
    height: 100,
    nodes: [
      WorldMapNode(id: 'a', regionId: 'river', name: '河谷', x: 20, y: 50, strategicValue: 65),
      WorldMapNode(id: 'b', regionId: 'harbor', name: '东港', x: 80, y: 50),
      WorldMapNode(id: 'c', regionId: 'north', name: '北林', x: 50, y: 10, strategicValue: 85),
    ],
    routes: [
      WorldMapRoute(
        id: 'river-harbor', fromRegionId: 'river', toRegionId: 'harbor',
        distance: 8, roadLevel: 0, toll: 2, danger: 20,
      ),
      WorldMapRoute(
        id: 'river-north', fromRegionId: 'river', toRegionId: 'north',
        distance: 3, roadLevel: 2, toll: 1, danger: 5,
      ),
      WorldMapRoute(
        id: 'north-harbor', fromRegionId: 'north', toRegionId: 'harbor',
        distance: 3, roadLevel: 2, toll: 1, danger: 5,
      ),
    ],
  );

  test('map topology serializes and shortest route selects lower travel cost', () {
    final restored = WorldMapState.fromJson(map.toJson());
    expect(restored.toJson(), map.toJson());
    final quote = restored.shortestRoute('river', 'harbor');
    expect(quote, isNotNull);
    expect(quote!.routeIds, ['river-north', 'north-harbor']);
    expect(quote.distance, 6);
    expect(quote.travelCost, 4);
    expect(quote.toll, 2);
    expect(quote.danger, 10);
  });

  test('terrain and road quality both affect travel friction', () {
    const plain = WorldMapRoute(
      id: 'plain', fromRegionId: 'a', toRegionId: 'b',
      distance: 5, terrain: WorldTerrain.plains,
    );
    const mountain = WorldMapRoute(
      id: 'mountain', fromRegionId: 'a', toRegionId: 'b',
      distance: 5, terrain: WorldTerrain.mountain,
    );
    const improvedMountain = WorldMapRoute(
      id: 'improved-mountain', fromRegionId: 'a', toRegionId: 'b',
      distance: 5, terrain: WorldTerrain.mountain, roadLevel: 3,
    );
    expect(plain.travelCost, 5);
    expect(mountain.travelCost, 8);
    expect(improvedMountain.travelCost, 5);
  });

  test('cross-region task route contract survives save and reload', () {
    const task = SocietyTask(
      id: 'shipment',
      action: SocietyAction.transport,
      actorIds: ['carrier'],
      regionId: 'river',
      targetRegionId: 'harbor',
      amount: 12,
      routeCost: 4,
      routeToll: 2,
      routeDanger: 15,
      travelDays: 2,
    );
    final restored = SocietyTask.fromJson(task.toJson());
    expect(restored.toJson(), task.toJson());
  });

  test('disabled roads disconnect regions without inventing a path', () {
    const disconnected = WorldMapState(
      nodes: [
        WorldMapNode(id: 'a', regionId: 'river', name: '河谷', x: 10, y: 10),
        WorldMapNode(id: 'b', regionId: 'harbor', name: '东港', x: 90, y: 90),
      ],
      routes: [
        WorldMapRoute(
          id: 'closed-road', fromRegionId: 'river', toRegionId: 'harbor',
          distance: 5, enabled: false,
        ),
      ],
    );
    expect(disconnected.shortestRoute('river', 'harbor'), isNull);
  });

  test('regional transport is charged by map route cost and toll', () {
    const state = IntegratedWorldState(
      society: SocietyWorldState(
        day: 2,
        people: [
          SocietyPerson(id: 'carrier', name: '运夫', role: SocietyRole.carrier),
        ],
        regions: [
          SocietyRegion(id: 'river', name: '河谷', warehouse: 30, treasury: 200),
          SocietyRegion(id: 'harbor', name: '东港', warehouse: 0, capacity: 100),
          SocietyRegion(id: 'north', name: '北林'),
        ],
      ),
      map: map,
    );
    final scheduled = const WorldTransactionEngine().execute(
      initial: state,
      transactionId: 'schedule-road-transport',
      advanceDay: false,
      intents: const [
        WorldIntent(
          id: 'schedule', type: WorldIntentType.scheduleSocietyTask,
          regionId: 'river', actorIds: ['carrier'],
          societyTask: SocietyTask(
            id: 'transport-task', action: SocietyAction.transport,
            actorIds: ['carrier'], regionId: 'river', targetRegionId: 'harbor',
            amount: 10,
          ),
        ),
      ],
    ).state;
    expect(scheduled.society.tasks.single.routeCost, 4);
    expect(scheduled.society.tasks.single.routeDanger, 10);
    expect(scheduled.society.tasks.single.travelDays, 2);
    final inTransit = const WorldTransactionEngine().execute(
      initial: scheduled,
      transactionId: 'settle-road-transport-day-1',
      intents: const [],
      advanceDay: true,
    ).state;
    expect(inTransit.society.tasks.single.travelDays, 1);
    expect(inTransit.society.regions.firstWhere((item) => item.id == 'river').warehouse, 30);
    expect(inTransit.society.regions.firstWhere((item) => item.id == 'harbor').market, 0);
    final settled = const WorldTransactionEngine().execute(
      initial: inTransit,
      transactionId: 'settle-road-transport-day-2',
      intents: const [],
      advanceDay: true,
    ).state;
    expect(settled.society.completedTaskIds, contains('transport-task'));
    expect(settled.society.tasks, isEmpty);
    expect(settled.society.regions.firstWhere((item) => item.id == 'river').warehouse, 20);
    expect(settled.society.regions.firstWhere((item) => item.id == 'river').treasury, 118);
    expect(settled.society.regions.firstWhere((item) => item.id == 'harbor').market, 9);
  });

  test('world validation rejects map nodes that reference unknown regions', () {
    const state = IntegratedWorldState(
      society: SocietyWorldState(
        regions: [SocietyRegion(id: 'river', name: '河谷')],
      ),
      map: WorldMapState(
        nodes: [
          WorldMapNode(id: 'a', regionId: 'river', name: '河谷', x: 10, y: 10),
          WorldMapNode(id: 'missing', regionId: 'unknown', name: '未知', x: 90, y: 90),
        ],
      ),
    );
    expect(
      () => const WorldTransactionEngine().execute(
        initial: state,
        transactionId: 'invalid-map',
        intents: const [],
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('fortifications in intermediate regions protect the entire route', () {
    const state = IntegratedWorldState(
      society: SocietyWorldState(
        people: [
          SocietyPerson(id: 'carrier', name: '运夫', role: SocietyRole.carrier),
        ],
        regions: [
          SocietyRegion(id: 'river', name: '河谷'),
          SocietyRegion(id: 'north', name: '北林'),
          SocietyRegion(id: 'harbor', name: '东港'),
        ],
      ),
      buildings: [
        SocietyBuilding(
          id: 'north-castle', regionId: 'north',
          type: SocietyBuildingType.castle,
        ),
      ],
      map: WorldMapState(
        nodes: [
          WorldMapNode(id: 'river-node', regionId: 'river', name: '河谷', x: 10, y: 50),
          WorldMapNode(id: 'north-node', regionId: 'north', name: '北林', x: 50, y: 10),
          WorldMapNode(id: 'harbor-node', regionId: 'harbor', name: '东港', x: 90, y: 50),
        ],
        routes: [
          WorldMapRoute(id: 'river-north', fromRegionId: 'river', toRegionId: 'north',
            distance: 2, roadLevel: 1, danger: 20),
          WorldMapRoute(id: 'north-harbor', fromRegionId: 'north', toRegionId: 'harbor',
            distance: 2, roadLevel: 1, danger: 20),
        ],
      ),
    );
    final result = const WorldTransactionEngine().execute(
      initial: state,
      transactionId: 'intermediate-defense',
      advanceDay: false,
      intents: const [
        WorldIntent(
          id: 'schedule', type: WorldIntentType.scheduleSocietyTask,
          regionId: 'river', actorIds: ['carrier'],
          societyTask: SocietyTask(
            id: 'shipment', action: SocietyAction.transport,
            actorIds: ['carrier'], regionId: 'river', targetRegionId: 'harbor',
            amount: 1,
          ),
        ),
      ],
    );
    expect(result.state.society.tasks.single.routeDanger, 32);
  });

  test('cross-region tasks cannot be scheduled without a connected road', () {
    const state = IntegratedWorldState(
      society: SocietyWorldState(
        people: [
          SocietyPerson(id: 'carrier', name: '运夫', role: SocietyRole.carrier),
        ],
        regions: [
          SocietyRegion(id: 'river', name: '河谷'),
          SocietyRegion(id: 'harbor', name: '东港'),
        ],
      ),
      map: WorldMapState(
        nodes: [
          WorldMapNode(id: 'a', regionId: 'river', name: '河谷', x: 10, y: 10),
          WorldMapNode(id: 'b', regionId: 'harbor', name: '东港', x: 90, y: 90),
        ],
      ),
    );
    expect(
      () => const WorldTransactionEngine().execute(
        initial: state,
        transactionId: 'no-road',
        advanceDay: false,
        intents: const [
          WorldIntent(
            id: 'schedule', type: WorldIntentType.scheduleSocietyTask,
            regionId: 'river', actorIds: ['carrier'],
            societyTask: SocietyTask(
              id: 'transport-task', action: SocietyAction.transport,
              actorIds: ['carrier'], regionId: 'river', targetRegionId: 'harbor',
            ),
          ),
        ],
      ),
      throwsA(isA<StateError>()),
    );
  });
}
