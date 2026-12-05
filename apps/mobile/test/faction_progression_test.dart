import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/faction.dart';
import 'package:wandao_changsheng/domain/faction_progression.dart';

void main() {
  test('faction grade advances from accumulated contribution and treasury', () {
    final faction = Faction(
      id: 'f1', name: '青云宗', type: FactionType.sect,
      members: const {
        'p1': FactionMember(characterId: 'p1', rank: FactionRank.leader, contribution: 40),
        'p2': FactionMember(characterId: 'p2', contribution: 30),
      },
      reputation: 20,
      resources: const {'spirit_stone': 3},
    );
    final result = const FactionProgressionEngine().evaluate(faction);
    expect(result.score, 105);
    expect(result.faction.level, 2);
    expect(result.nextThreshold, 200);
  });

  test('faction grade does not rise without reaching the threshold', () {
    final faction = Faction(
      id: 'f2', name: '归元门', type: FactionType.sect,
      members: const {'p1': FactionMember(characterId: 'p1', rank: FactionRank.leader)},
    );
    expect(const FactionProgressionEngine().evaluate(faction).faction.level, 1);
  });
}
