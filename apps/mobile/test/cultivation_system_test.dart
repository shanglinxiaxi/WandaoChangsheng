import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/cultivation_system.dart';

void main() {
  const engine = CultivationEngine();

  test('ordinary practice starts from the 25 experience baseline', () {
    const state = CultivationState(energy: 100, spiritStones: 5);
    final result = engine.practice(state, const CultivationInput(
      day: 1, hours: 4, constitution: 0, comprehension: 0,
      environmentQuality: 0, insightRoll: 9999, realmDailyCap: 100,
      spiritStoneCostPerSession: 0,
    ));
    expect(result.gainedExperience, 25);
    expect(result.state.energy, 80);
  });

  test('constitution, technique and environment improve cultivation', () {
    const base = CultivationState(energy: 100, spiritStones: 5);
    final plain = engine.practice(base, const CultivationInput(
      day: 1, hours: 4, constitution: 0, comprehension: 0,
      environmentQuality: 0, insightRoll: 9999, spiritStoneCostPerSession: 0,
    ));
    final enhanced = engine.practice(base, const CultivationInput(
      day: 1, hours: 4, constitution: 20, comprehension: 0,
      environmentQuality: 100, insightRoll: 9999,
      technique: CultivationTechnique(id: 't1', name: '青木吐纳诀',
        tier: 3, proficiency: 5000, bonusPercent: 20),
      spiritStoneCostPerSession: 0,
    ));
    expect(enhanced.gainedExperience, greaterThan(plain.gainedExperience));
  });

  test('daily realm cap prevents unlimited repeated clicks', () {
    const state = CultivationState(energy: 100, spiritStones: 10);
    final first = engine.practice(state, const CultivationInput(
      day: 2, hours: 4, constitution: 10, comprehension: 10,
      environmentQuality: 50, insightRoll: 9999, realmDailyCap: 30,
      spiritStoneCostPerSession: 0,
    ));
    final second = engine.practice(first.state, const CultivationInput(
      day: 2, hours: 4, constitution: 10, comprehension: 10,
      environmentQuality: 50, insightRoll: 9999, realmDailyCap: 30,
      spiritStoneCostPerSession: 0,
    ));
    expect(first.gainedExperience + second.gainedExperience, 30);
    expect(second.gainedExperience, 0);
  });

  test('insight depends on comprehension, technique proficiency and environment', () {
    final low = engine.insightChance(
      comprehension: 1, techniqueProficiency: 0,
      experienceCount: 0, environmentQuality: 0);
    final high = engine.insightChance(
      comprehension: 80, techniqueProficiency: 5000,
      experienceCount: 10, environmentQuality: 100);
    expect(high, greaterThan(low));
  });

  test('practice cannot spend unavailable energy or stones', () {
    expect(() => engine.practice(
      const CultivationState(energy: 1, spiritStones: 0),
      const CultivationInput(day: 1, hours: 4, constitution: 10,
        comprehension: 10, environmentQuality: 50, insightRoll: 0),
    ), throwsStateError);
  });

  test('world day cannot move backwards', () {
    expect(() => engine.practice(
      const CultivationState(lastPracticeDay: 5, energy: 100, spiritStones: 5),
      const CultivationInput(day: 4, hours: 1, constitution: 10,
        comprehension: 10, environmentQuality: 50, insightRoll: 0,
        spiritStoneCostPerSession: 0),
    ), throwsStateError);
  });
  test('breakthrough requires accumulated progress and consumes resources', () {
    const state = CultivationState(
      realmProgress: 100,
      energy: 100,
      spiritStones: 3,
    );
    final result = engine.attemptBreakthrough(
      current: state,
      day: 1,
      comprehension: 100,
      constitution: 100,
      roll: 0,
    );
    expect(result.success, isTrue);
    expect(result.state.realmStage, 1);
    expect(result.state.realmProgress, 0);
    expect(result.state.energy, 60);
    expect(result.state.spiritStones, 0);
  });

  test('failed breakthrough costs resources but does not grant a realm stage', () {
    const state = CultivationState(
      realmProgress: 100,
      energy: 100,
      spiritStones: 3,
    );
    final result = engine.attemptBreakthrough(
      current: state,
      day: 1,
      comprehension: 0,
      constitution: 0,
      roll: 99,
    );
    expect(result.success, isFalse);
    expect(result.state.realmStage, 0);
    expect(result.state.energy, 60);
    expect(result.state.spiritStones, 0);
    expect(result.state.realmProgress, lessThan(100));
  });

  test('breakthrough cannot bypass progress or resource requirements', () {
    expect(() => engine.attemptBreakthrough(
      current: const CultivationState(energy: 100, spiritStones: 3),
      day: 1, comprehension: 50, constitution: 50, roll: 0,
    ), throwsStateError);
  });

}
