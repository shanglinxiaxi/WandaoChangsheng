import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/technique_creation.dart';

void main() {
  const engine = TechniqueCreationEngine();

  test('self-created technique derives tier and defects from real cultivation progress', () {
    final result = engine.create(const TechniqueCreationInput(
      id: 'custom-1',
      name: '青木回灵诀',
      direction: TechniqueDirection.qi,
      principle: '引木灵入脉，循环温养灵台',
      insightCount: 5,
      comprehension: 65,
      constitution: 70,
      existingProficiency: 800,
    ));
    expect(result.technique.name, '青木回灵诀');
    expect(result.technique.source, '自创');
    expect(result.technique.direction, '炼气');
    expect(result.technique.tier, 2);
    expect(result.technique.bonusPercent, greaterThan(0));
    expect(result.technique.principle, '引木灵入脉，循环温养灵台');
  });

  test('creation cannot skip insight or core principle requirements', () {
    expect(() => engine.create(const TechniqueCreationInput(
      id: 'custom-2', name: '空名诀', direction: TechniqueDirection.attack,
      principle: '攻伐', insightCount: 0, comprehension: 80,
      constitution: 80, existingProficiency: 1000,
    )), throwsStateError);
    expect(() => engine.create(const TechniqueCreationInput(
      id: 'custom-3', name: '空名诀', direction: TechniqueDirection.attack,
      principle: '', insightCount: 3, comprehension: 80,
      constitution: 80, existingProficiency: 1000,
    )), throwsArgumentError);
  });

  test('low compatibility creates a visible defect rather than hiding it', () {
    final result = engine.create(const TechniqueCreationInput(
      id: 'custom-4', name: '烈火焚心诀',
      direction: TechniqueDirection.attack,
      principle: '以火灵强行冲脉',
      insightCount: 1, comprehension: 10,
      constitution: 5, existingProficiency: 0,
    ));
    expect(result.technique.defects, contains('灵气运转不稳'));
  });
}
