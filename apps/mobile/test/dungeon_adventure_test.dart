import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/character.dart';
import 'package:wandao_changsheng/domain/dungeon.dart';
import 'package:wandao_changsheng/domain/dungeon_adventure.dart';

void main() {
  const engine = DungeonAdventureEngine();
  const player = PlayerCharacter(id: 'p1', name: '王云成',
    baseAttributes: CharacterAttributes(
      vitality: 30, spirit: 30, attack: 30, defense: 30,
      speed: 30, comprehension: 30, constitution: 30,
    ));
  const dungeon = Dungeon(
    id: 'd1', name: '青木灵境', seed: 9, ecology: '青木',
    resources: ['青灵草'], danger: 2,
  );

  test('unentered dungeon cannot be explored', () {
    expect(() => engine.exploreNext(dungeon: dungeon, player: player, roll: 0),
      throwsStateError);
  });

  test('dungeon has five meaningful stages and a final guardian', () {
    var current = engine.enter(dungeon);
    final first = engine.exploreNext(dungeon: current, player: player, roll: 0);
    current = first.dungeon;
    expect(first.encounter, DungeonEncounterType.discovery);
    expect(first.rewardItemId, 'research_material');
    final second = engine.exploreNext(dungeon: current, player: player, roll: 0);
    current = second.dungeon;
    expect(second.encounter, DungeonEncounterType.guardian);
    final third = engine.exploreNext(dungeon: current, player: player, roll: 0);
    current = third.dungeon;
    expect(third.encounter, DungeonEncounterType.insight);
    final fourth = engine.exploreNext(dungeon: current, player: player, roll: 0);
    current = fourth.dungeon;
    expect(fourth.encounter, DungeonEncounterType.treasure);
    final fifth = engine.exploreNext(dungeon: current, player: player, roll: 0);
    expect(fifth.encounter, DungeonEncounterType.boss);
    expect(fifth.dungeon.bossDefeated, isTrue);
    expect(fifth.rewardItemId, 'legacy_relic');
  });

  test('failed guardian encounter does not advance exploration progress', () {
    final current = engine.enter(dungeon);
    final first = engine.exploreNext(dungeon: current, player: player, roll: 0);
    final result = engine.exploreNext(dungeon: first.dungeon, player: player, roll: 99);
    final next = engine.exploreNext(dungeon: result.dungeon, player: player, roll: 99);
    expect(next.stage, 2);
    expect(next.success, isFalse);
    expect(next.dungeon.exploredStages, 1);
  });
}
