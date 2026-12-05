import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/core_game_repository.dart';
import 'package:wandao_changsheng/domain/valley_world_engine.dart';
import 'package:wandao_changsheng/domain/society_simulation.dart';
import 'package:wandao_changsheng/valley_campaign_page.dart';

class _FakeValleyRepository extends CoreGameRepository {
  ValleyWorldState state = const ValleyWorldState();
  final List<Map<String, Object?>> ledger = [];
  final List<Map<String, Object?>> events = [];
  SocietyWorldState society = const SocietyWorldState(
    people: [
      SocietyPerson(id: 'farmer_1', name: '田户·周', role: SocietyRole.farmer, skill: 2),
      SocietyPerson(id: 'merchant_1', name: '行商·沈', role: SocietyRole.merchant, skill: 2),
      SocietyPerson(id: 'carrier_1', name: '运夫·赵', role: SocietyRole.carrier),
      SocietyPerson(id: 'official_1', name: '书吏·顾', role: SocietyRole.official),
    ],
    households: [
      SocietyHousehold(id: 'house_a', regionId: 'river', population: 8, grain: 40, farmland: 6, taxRate: 10),
      SocietyHousehold(id: 'house_b', regionId: 'river', population: 5, grain: 24, farmland: 3, taxRate: 15),
    ],
    regions: [SocietyRegion(id: 'river', name: '河谷州'), SocietyRegion(id: 'harbor', name: '东港')],
  );

  @override
  Future<WorldTickResult> settleWorldTick({
    required String tickId,
    required ValleyActionType action,
    required SocietyWorldState initialSocietyState,
    String? actorId,
    String worldId = 'hegu_zhou',
  }) async {
    final valleyResult = const ValleyWorldEngine().apply(
      state,
      actionId: tickId,
      action: action,
      actorId: actorId,
    );
    final societyResult = const SocietySimulationEngine().settleDay(society);
    state = valleyResult.state;
    society = societyResult.state;
    return WorldTickResult(valley: valleyResult, society: societyResult);
  }

  @override
  Future<SocietyWorldState> loadSocietyWorldState({String worldId = 'hegu_zhou'}) async => society;

  @override
  Future<void> saveSocietyWorldState(SocietyWorldState state, {String worldId = 'hegu_zhou'}) async { society = state; }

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
    expect(find.text('河谷州社会运行面板'), findsOneWidget);
    expect(find.textContaining('田户·周'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('组织生产'), 250, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('组织生产'));
    await tester.pumpAndSettle();

    expect(repository.state.day, 2);
    expect(repository.state.fieldGrain, 50);
    expect(repository.state.grain, 100);

    await tester.scrollUntilVisible(find.text('粮食入仓'), 250, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('粮食入仓'));
    await tester.pumpAndSettle();
    expect(repository.state.day, 3);
    expect(repository.state.fieldGrain, 30);
    expect(repository.state.grain, 120);
    expect(repository.ledger.any((row) => row['resource'] == 'grain' && row['delta'] == 20), isTrue);

    await tester.scrollUntilVisible(find.text('推进社会运行一日'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('推进社会运行一日'));
    await tester.pumpAndSettle();
    expect(repository.society.day, 3);
    expect(repository.state.day, 3);
  });
}
