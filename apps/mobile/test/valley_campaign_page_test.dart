import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/core_game_repository.dart';
import 'package:wandao_changsheng/domain/valley_world_engine.dart';
import 'package:wandao_changsheng/domain/society_simulation.dart';
import 'package:wandao_changsheng/domain/world_transaction_engine.dart';
import 'package:wandao_changsheng/valley_campaign_page.dart';

class _FakeValleyRepository extends CoreGameRepository {
  ValleyWorldState state = const ValleyWorldState();
  final List<Map<String, Object?>> ledger = [];
  final List<Map<String, Object?>> events = [];
  IntegratedWorldState? integrated;
  SocietyWorldState society = const SocietyWorldState(
    people: [
      SocietyPerson(id: 'farmer_1', name: '田户·周', role: SocietyRole.farmer, skill: 2),
      SocietyPerson(id: 'merchant_1', name: '行商·沈', role: SocietyRole.merchant, skill: 2),
      SocietyPerson(id: 'carrier_1', name: '运夫·赵', role: SocietyRole.carrier),
      SocietyPerson(id: 'official_1', name: '书吏·顾', role: SocietyRole.official),
    ],
    households: [
      SocietyHousehold(id: 'house_a', regionId: 'river', population: 60, grain: 240, farmland: 3, taxRate: 10),
      SocietyHousehold(id: 'house_b', regionId: 'river', population: 40, grain: 160, farmland: 2, taxRate: 15),
    ],
    regions: [
      SocietyRegion(id: 'river', name: '河谷州', warehouse: 100, capacity: 120, treasury: 80),
      SocietyRegion(id: 'harbor', name: '东港'),
    ],
  );

  @override
  Future<WorldTickResult> settleWorldTick({
    required String tickId,
    required ValleyActionType action,
    required SocietyWorldState initialSocietyState,
    IntegratedWorldState? initialIntegratedState,
    String? actorId,
    String worldId = 'hegu_zhou',
  }) async {
    const coupler = SocietyValleyCoupler();
    final projected = coupler.projectSocietyToValley(state, society);
    final actionResult = const ValleyWorldEngine().apply(
      projected,
      actionId: tickId,
      action: action,
      actorId: actorId,
    );
    final preparedSociety = coupler.applyValleyToSociety(society, actionResult.state, action: action);
    integrated ??= initialIntegratedState ?? IntegratedWorldState(society: society);
    final integratedBefore = IntegratedWorldState(
      society: preparedSociety,
      land: integrated!.land,
      buildings: integrated!.buildings,
      projects: integrated!.projects,
      stocks: integrated!.stocks,
      health: integrated!.health,
      contractors: integrated!.contractors,
      events: integrated!.events,
      map: integrated!.map,
    );
    final integratedResult = const WorldTransactionEngine().execute(
      initial: integratedBefore,
      transactionId: tickId,
      intents: const [],
      advanceDay: true,
    );
    integrated = integratedResult.state;
    final societyResult = SocietySettlement(
      integratedResult.state.society,
      integratedResult.summaries,
    );
    final finalValley = coupler.projectSocietyToValley(actionResult.state, societyResult.state);
    final valleyResult = ValleyActionResult(
      state: finalValley,
      actionId: actionResult.actionId,
      action: actionResult.action,
      actorId: actionResult.actorId,
      summary: actionResult.summary,
      deltas: actionResult.deltas,
      eventId: actionResult.eventId,
    );
    state = valleyResult.state;
    society = societyResult.state;
    for (final delta in valleyResult.deltas) {
      ledger.add({
        'resource': delta.resource,
        'delta': delta.delta,
        'day': state.day,
        'action_id': tickId,
        'actor_id': valleyResult.actorId,
      });
    }
    events.add({
      'day': state.day,
      'event_type': action.name,
      'payload': valleyResult.summary,
      'actor_id': valleyResult.actorId,
    });
    return WorldTickResult(
      valley: valleyResult,
      society: societyResult,
      ledger: List.unmodifiable(ledger),
      events: List.unmodifiable(events),
      integrated: integrated,
    );
  }

  @override
  Future<SocietyWorldState> loadSocietyWorldState({String worldId = 'hegu_zhou'}) async => society;

  @override
  Future<void> saveSocietyWorldState(SocietyWorldState state, {String worldId = 'hegu_zhou'}) async {
    society = state;
    final current = integrated;
    if (current != null) {
      integrated = IntegratedWorldState(
        society: state, land: current.land, buildings: current.buildings,
        projects: current.projects, stocks: current.stocks, health: current.health,
        contractors: current.contractors, events: current.events,
        map: current.map,
      );
    }
  }

  @override
  Future<IntegratedWorldState> loadIntegratedWorldState({String worldId = 'hegu_zhou'}) async =>
      integrated ?? IntegratedWorldState(society: society);

  @override
  Future<void> saveIntegratedWorldState(IntegratedWorldState state, {String worldId = 'hegu_zhou'}) async {
    integrated = state;
    society = state.society;
  }

  @override
  Future<WorldTransactionResult> executeIntegratedWorldTick({
    required String tickId,
    required IntegratedWorldState initialState,
    required List<WorldIntent> intents,
    String worldId = 'hegu_zhou',
    bool advanceDay = true,
  }) async {
    final result = const WorldTransactionEngine().execute(
      initial: integrated ?? initialState,
      transactionId: tickId,
      intents: intents,
      advanceDay: advanceDay,
    );
    integrated = result.state;
    society = result.state.society;
    return result;
  }

  @override
  Future<SocietySettlement> settleSocietyDay({required String settlementId, required SocietyWorldState initialState, String worldId = 'hegu_zhou'}) async {
    final result = const SocietySimulationEngine().settleDay(society);
    society = result.state;
    return result;
  }

  @override
  Future<ValleyWorldState> loadValleyWorldState({String worldId = 'hegu_zhou'}) async => state;

  @override
  Future<List<Map<String, Object?>>> loadValleyLedger({String worldId = 'hegu_zhou'}) async => List.unmodifiable(ledger);

  @override
  Future<List<Map<String, Object?>>> loadValleyEvents({String worldId = 'hegu_zhou'}) async => List.unmodifiable(events);

  @override
  Future<ValleyActionResult> settleValleyAction({
    required String actionId,
    required ValleyActionType action,
    String? actorId,
    String worldId = 'hegu_zhou',
  }) async {
    final result = const ValleyWorldEngine().apply(
      state,
      actionId: actionId,
      action: action,
      actorId: actorId,
    );
    state = result.state;
    for (final delta in result.deltas) {
      ledger.add({
        'resource': delta.resource,
        'delta': delta.delta,
        'day': state.day,
        'action_id': actionId,
        'actor_id': result.actorId,
      });
    }
    events.add({
      'day': state.day,
      'event_type': action.name,
      'payload': result.summary,
      'actor_id': result.actorId,
    });
    return result;
  }
}

void main() {
  testWidgets('campaign walks the player through production and storage', (tester) async {
    final repository = _FakeValleyRepository();
    await tester.pumpWidget(MaterialApp(home: ValleyCampaignPage(repository: repository)));
    await tester.pumpAndSettle();

    expect(find.text('第一课：观察田间、仓廪、市场、官库与主事人物。'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('组织生产'), 250, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('组织生产'));
    await tester.pumpAndSettle();

    expect(repository.state.day, 2);
    expect(repository.state.fieldGrain, 50);
    expect(repository.state.grain, 99);

    await tester.scrollUntilVisible(find.text('粮食入仓'), 250, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('粮食入仓'));
    await tester.pumpAndSettle();
    expect(repository.state.day, 3);
    expect(repository.state.fieldGrain, 29);
    expect(repository.state.grain, 119);
    expect(repository.ledger.any((row) => row['resource'] == 'grain' && row['delta'] == 21), isTrue);

    await tester.scrollUntilVisible(find.text('河谷诸郡社会运行面板'), 250, scrollable: find.byType(Scrollable).first);
    expect(find.text('河谷诸郡社会运行面板'), findsOneWidget);
    expect(find.textContaining('地区：'), findsOneWidget);
    expect(find.textContaining('道路：'), findsOneWidget);
    expect(find.textContaining('田户·周'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('推进社会运行一日'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('推进社会运行一日'));
    await tester.pumpAndSettle();
    expect(repository.society.day, 3);
    expect(repository.state.day, 3);
  });
}
