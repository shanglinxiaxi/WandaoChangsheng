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
    String worldId = 'hegu_zhou',
  }) async {
    final result = const ValleyWorldEngine().apply(state, actionId: actionId, action: action);
    state = result.state;
    for (final delta in result.deltas) {
      ledger.add({
        'resource': delta.resource,
        'delta': delta.delta,
        'day': state.day,
        'action_id': actionId,
      });
    }
    events.add({
      'day': state.day,
      'event_type': action.name,
      'payload': result.summary,
    });
    return result;
  }
}

void main() {
  testWidgets('valley campaign teaches through a real action and shows ledger', (tester) async {
    final repository = _FakeValleyRepository();
    await tester.pumpWidget(MaterialApp(
      home: ValleyCampaignPage(repository: repository),
    ));
    await tester.pumpAndSettle();

    expect(find.text('第一课：观察粮食、官库、仓储、粮价与地方秩序。先理解现状，再选择行动。'), findsOneWidget);
    await tester.tap(find.text('组织收储'));
    await tester.pumpAndSettle();

    expect(repository.state.day, 2);
    expect(repository.state.grain, 120);
    expect(find.textContaining('入仓粮食 20 石'), findsOneWidget);
    expect(find.textContaining('grain  +20'), findsOneWidget);
    expect(find.textContaining('第2日 · harvest'), findsOneWidget);
  });
}
