import 'cultivation_system.dart';

enum TechniqueDirection { qi, body, attack, defense, movement, spirit }

extension TechniqueDirectionLabel on TechniqueDirection {
  String get chineseName => switch (this) {
    TechniqueDirection.qi => '炼气',
    TechniqueDirection.body => '炼体',
    TechniqueDirection.attack => '攻击',
    TechniqueDirection.defense => '防御',
    TechniqueDirection.movement => '身法',
    TechniqueDirection.spirit => '神识',
  };
}

class TechniqueCreationInput {
  const TechniqueCreationInput({
    required this.id,
    required this.name,
    required this.direction,
    required this.principle,
    required this.insightCount,
    required this.comprehension,
    required this.constitution,
    required this.existingProficiency,
  });
  final String id;
  final String name;
  final TechniqueDirection direction;
  final String principle;
  final int insightCount;
  final int comprehension;
  final int constitution;
  final int existingProficiency;
}

class TechniqueCreationResult {
  const TechniqueCreationResult({
    required this.technique,
    required this.summary,
  });
  final CultivationTechnique technique;
  final String summary;
}

class TechniqueCreationEngine {
  const TechniqueCreationEngine();

  TechniqueCreationResult create(TechniqueCreationInput input) {
    if (input.id.trim().isEmpty || input.name.trim().isEmpty) {
      throw ArgumentError('功法编号与名称不能为空');
    }
    if (input.principle.trim().isEmpty) throw ArgumentError('必须先明确功法核心理念');
    if (input.insightCount < 1) throw StateError('尚无顿悟积累，暂时无法自创功法');
    if (input.comprehension < 0 || input.constitution < 0 ||
        input.existingProficiency < 0) {
      throw ArgumentError('人物创作参数无效');
    }
    final tier = (1 + (input.insightCount ~/ 3)).clamp(1, 9).toInt();
    final bonus = (5 + input.comprehension ~/ 2 +
        input.existingProficiency ~/ 500 + input.insightCount * 2)
        .clamp(5, 60).toInt();
    final compatibility = (50 + input.constitution +
        input.comprehension ~/ 2 - tier * 4).clamp(20, 100).toInt();
    final defects = <String>[];
    if (compatibility < 60) defects.add('灵气运转不稳');
    if (tier >= 3 && input.comprehension < 40) defects.add('心神损耗');
    if (input.insightCount < tier * 2) defects.add('法门尚未完善');
    final technique = CultivationTechnique(
      id: input.id,
      name: input.name.trim(),
      tier: tier,
      proficiency: 0,
      bonusPercent: bonus,
      compatibility: compatibility,
      defects: defects,
      source: '自创',
      direction: input.direction.chineseName,
      principle: input.principle.trim(),
    );
    final summary = defects.isEmpty
        ? '功法初稿形成，结构暂未发现明显缺陷，仍需长期验证。'
        : '功法初稿形成，但发现：${defects.join('、')}。后续可通过修炼与顿悟逐步完善。';
    return TechniqueCreationResult(technique: technique, summary: summary);
  }
}
