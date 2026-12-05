import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/core_game_repository.dart';
import 'package:wandao_changsheng/domain/valley_world_engine.dart';
import 'package:wandao_changsheng/valley_campaign_page.dart';

class _FakeValleyRepository extends CoreGameRepository {
  ValleyWorldState state = const ValleyWorldState();
  final List<Map<String, Object?>> ledger = [];
  final List<Map<String, Object?>> events = [];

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
    expect(repository.state.grain, 100);
    expect(find.textContaining('田间待收粮'), findsOneWidget);
    expect(find.textContaining('田间收获 50 石'), findsOneWidget);
    expect(find.textContaining('field_grain  +50'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('粮食入仓'), 250, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('粮食入仓'));
    await tester.pumpAndSettle();
    expect(repository.state.day, 3);
    expect(repository.state.fieldGrain, 30);
    expect(repository.state.grain, 120);
    expect(find.textContaining('grain  +20'), findsOneWidget);
  });
}
