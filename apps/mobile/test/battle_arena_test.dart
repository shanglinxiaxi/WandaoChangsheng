import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/battle_arena.dart';

void main() {
  const arena = BattleArena();
  const army = BattleSide(
    name: '玩家军团',
    tactic: BattleTactic.flanking,
    units: [
      BattleUnit(name: '剑卫', attack: 24, defense: 15, health: 120, speed: 9),
      BattleUnit(name: '术士', attack: 28, defense: 8, health: 85, speed: 7),
      BattleUnit(name: '医者', attack: 12, defense: 12, health: 95, speed: 5),
    ],
  );

  test('same seed and inputs produce the same battle result', () {
    final first = arena.resolve(seed: 7788, stage: 1, player: army);
    final second = arena.resolve(seed: 7788, stage: 1, player: army);

    expect(first.outcome, second.outcome);
    expect(first.rounds, second.rounds);
    expect(first.reward, second.reward);
    expect(first.enemyTactic, second.enemyTactic);
    expect(
      first.log.map((entry) => entry.description).toList(),
      second.log.map((entry) => entry.description).toList(),
    );
  });

  test('battle always terminates within the round limit', () {
    final result = arena.resolve(seed: 42, stage: 50, player: army);
    expect(result.rounds, inInclusiveRange(1, 20));
    expect(result.reward, inInclusiveRange(0, 1000));
  });

  test('defeat and draw do not grant victory rewards', () {
    const weakArmy = BattleSide(
      name: '见习队',
      tactic: BattleTactic.defense,
      units: [BattleUnit(name: '学徒', attack: 1, defense: 0, health: 1, speed: 1)],
    );
    final result = arena.resolve(seed: 1, stage: 20, player: weakArmy);
    if (result.outcome != BattleOutcome.victory) {
      expect(result.reward, 0);
    }
  });

  test('invalid stage and invalid unit data are rejected', () {
    expect(
      () => arena.resolve(seed: 1, stage: 0, player: army),
      throwsArgumentError,
    );
    const invalid = BattleSide(
      name: '无效军团',
      tactic: BattleTactic.assault,
      units: [BattleUnit(name: '空壳', attack: 1, defense: 1, health: 0, speed: 1)],
    );
    expect(
      () => arena.resolve(seed: 1, stage: 1, player: invalid),
      throwsArgumentError,
    );
  });
}
