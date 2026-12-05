import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/battle_reward_ledger.dart';

void main() {
  test('repeat victories receive diminishing rewards with a floor', () {
    final ledger = BattleRewardLedger();
    final multipliers = List.generate(
      6,
      (_) => ledger.recordVictory(stage: 1, baseReward: 100).multiplierPercent,
    );

    expect(multipliers, [100, 60, 40, 30, 100, 20]);
  });

  test('exemption is periodic and does not reset later diminishing rewards', () {
    final ledger = BattleRewardLedger();
    final quotes = List.generate(
      6,
      (_) => ledger.recordVictory(stage: 2, baseReward: 100),
    );

    expect(quotes[4].exemptionApplied, isTrue);
    expect(quotes[4].finalReward, 100);
    expect(quotes[5].exemptionApplied, isFalse);
    expect(quotes[5].finalReward, 20);
  });

  test('each stage has an independent diminishing counter', () {
    final ledger = BattleRewardLedger();
    ledger.recordVictory(stage: 1, baseReward: 100);
    ledger.recordVictory(stage: 1, baseReward: 100);

    final firstAtStageTwo =
        ledger.recordVictory(stage: 2, baseReward: 100);

    expect(firstAtStageTwo.attemptNumber, 1);
    expect(firstAtStageTwo.finalReward, 100);
  });

  test('reward counters can be exported and restored', () {
    final ledger = BattleRewardLedger();
    ledger.recordVictory(stage: 3, baseReward: 100);
    ledger.recordVictory(stage: 3, baseReward: 100);

    final restored = BattleRewardLedger()
      ..restoreState(ledger.exportState());
    final quote = restored.recordVictory(stage: 3, baseReward: 100);

    expect(quote.attemptNumber, 3);
    expect(quote.finalReward, 40);
  });

  test('invalid reward state is rejected', () {
    final ledger = BattleRewardLedger();
    expect(() => ledger.restoreState({0: 2}), throwsArgumentError);
    expect(() => ledger.recordVictory(stage: 1, baseReward: -1),
        throwsArgumentError);
  });
}
