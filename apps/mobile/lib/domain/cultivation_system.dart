enum CultivationRealm {
  mortal,
  qiRefining,
  foundation,
  goldenCore,
  nascentSoul,
  spiritTransformation,
  voidRefinement,
  integration,
  mahayana,
  immortal,
}

extension CultivationRealmLabel on CultivationRealm {
  String get chineseName => switch (this) {
    CultivationRealm.mortal => '凡人',
    CultivationRealm.qiRefining => '炼气',
    CultivationRealm.foundation => '筑基',
    CultivationRealm.goldenCore => '金丹',
    CultivationRealm.nascentSoul => '元婴',
    CultivationRealm.spiritTransformation => '化神',
    CultivationRealm.voidRefinement => '炼虚',
    CultivationRealm.integration => '合体',
    CultivationRealm.mahayana => '大乘',
    CultivationRealm.immortal => '真仙',
  };
}

CultivationRealm cultivationRealmFromName(String name) =>
    CultivationRealm.values.firstWhere(
      (realm) => realm.chineseName == name,
      orElse: () => CultivationRealm.mortal,
    );

class CultivationTechnique {
  const CultivationTechnique({
    required this.id,
    required this.name,
    this.tier = 1,
    this.proficiency = 0,
    this.bonusPercent = 0,
    this.compatibility = 100,
    this.defects = const [],
    this.source = '传承',
    this.direction = '炼气',
    this.principle = '循序吐纳',
  }) : assert(id != ''), assert(name != ''),
       assert(tier >= 1 && tier <= 9),
       assert(proficiency >= 0 && proficiency <= 10000),
       assert(compatibility >= 0 && compatibility <= 100);

  final String id;
  final String name;
  final int tier;
  final int proficiency;
  final int bonusPercent;
  final int compatibility;
  final List<String> defects;
  final String source;
  final String direction;
  final String principle;

  int get effectiveBonusPercent =>
      (bonusPercent + tier * 3 + proficiency ~/ 250).clamp(0, 80).toInt();

  Map<String, Object?> toJson() => {
    'id': id, 'name': name, 'tier': tier, 'proficiency': proficiency,
    'bonusPercent': bonusPercent, 'compatibility': compatibility, 'defects': defects,
    'source': source, 'direction': direction, 'principle': principle,
  };

  factory CultivationTechnique.fromJson(Map<String, dynamic> json) => CultivationTechnique(
    id: json['id'] as String, name: json['name'] as String,
    tier: json['tier'] as int? ?? 1, proficiency: json['proficiency'] as int? ?? 0,
    bonusPercent: json['bonusPercent'] as int? ?? 0,
    compatibility: json['compatibility'] as int? ?? 100,
    defects: (json['defects'] as List? ?? const []).cast<String>(),
    source: json['source'] as String? ?? '传承',
    direction: json['direction'] as String? ?? '炼气',
    principle: json['principle'] as String? ?? '循序吐纳',
  );

  CultivationTechnique improve({int proficiencyGain = 0, int? tier, bool resolveDefect = false}) =>
      CultivationTechnique(
        id: id,
        name: name,
        tier: tier ?? this.tier,
        proficiency: (proficiency + proficiencyGain).clamp(0, 10000).toInt(),
        bonusPercent: bonusPercent,
        compatibility: compatibility,
        defects: resolveDefect && compatibility >= 70 && defects.isNotEmpty
            ? defects.skip(1).toList() : defects,
        source: source,
        direction: direction,
        principle: principle,
      );
}

class CultivationState {
  const CultivationState({
    this.experience = 0,
    this.energy = 100,
    this.spiritStones = 0,
    this.realm = CultivationRealm.mortal,
    this.realmProgress = 0,
    this.realmStage = 0,
    this.dailyExperience = 0,
    this.lastPracticeDay = -1,
    this.insightCount = 0,
    this.technique,
    this.techniques = const [],
    this.autoCultivation = false,
  }) : assert(experience >= 0),
       assert(energy >= 0 && energy <= 100),
       assert(spiritStones >= 0),
       assert(realmProgress >= 0),
       assert(realmStage >= 0 && realmStage <= 3),
       assert(dailyExperience >= 0),
       assert(insightCount >= 0);

  final int experience;
  final int energy;
  final int spiritStones;
  final CultivationRealm realm;
  final int realmProgress;
  final int realmStage;
  final int dailyExperience;
  final int lastPracticeDay;
  final int insightCount;
  final CultivationTechnique? technique;
  final List<CultivationTechnique> techniques;
  final bool autoCultivation;

  CultivationState copyWith({
    int? experience,
    int? energy,
    int? spiritStones,
    CultivationRealm? realm,
    int? realmProgress,
    int? realmStage,
    int? dailyExperience,
    int? lastPracticeDay,
    int? insightCount,
    CultivationTechnique? technique,
    List<CultivationTechnique>? techniques,
    bool? autoCultivation,
  }) => CultivationState(
    experience: experience ?? this.experience,
    energy: energy ?? this.energy,
    spiritStones: spiritStones ?? this.spiritStones,
    realm: realm ?? this.realm,
    realmProgress: realmProgress ?? this.realmProgress,
    realmStage: realmStage ?? this.realmStage,
    dailyExperience: dailyExperience ?? this.dailyExperience,
    lastPracticeDay: lastPracticeDay ?? this.lastPracticeDay,
    insightCount: insightCount ?? this.insightCount,
    technique: technique ?? this.technique,
    techniques: techniques ?? this.techniques,
    autoCultivation: autoCultivation ?? this.autoCultivation,
  );

  Map<String, Object?> toJson() => {
    'experience': experience, 'energy': energy, 'spiritStones': spiritStones,
    'realm': realm.name, 'realmProgress': realmProgress, 'realmStage': realmStage,
    'dailyExperience': dailyExperience, 'lastPracticeDay': lastPracticeDay,
    'insightCount': insightCount, 'technique': technique?.toJson(),
    'techniques': techniques.map((item) => item.toJson()).toList(),
    'autoCultivation': autoCultivation,
  };

  factory CultivationState.fromJson(Map<String, dynamic> json) => CultivationState(
    experience: json['experience'] as int? ?? 0,
    energy: json['energy'] as int? ?? 100,
    spiritStones: json['spiritStones'] as int? ?? 0,
    realm: CultivationRealm.values.firstWhere(
      (value) => value.name == json['realm'], orElse: () => CultivationRealm.mortal),
    realmProgress: json['realmProgress'] as int? ?? 0,
    realmStage: json['realmStage'] as int? ?? 0,
    dailyExperience: json['dailyExperience'] as int? ?? 0,
    lastPracticeDay: json['lastPracticeDay'] as int? ?? -1,
    insightCount: json['insightCount'] as int? ?? 0,
    technique: json['technique'] is Map<String, dynamic>
      ? CultivationTechnique.fromJson(json['technique'] as Map<String, dynamic>) : null,
    techniques: (json['techniques'] as List? ?? const [])
      .map((item) => CultivationTechnique.fromJson(item as Map<String, dynamic>)).toList(),
    autoCultivation: json['autoCultivation'] as bool? ?? false,
  );
}

class CultivationInput {
  const CultivationInput({
    required this.day,
    required this.hours,
    required this.constitution,
    required this.comprehension,
    required this.environmentQuality,
    required this.insightRoll,
    this.technique,
    this.realmDailyCap = 100,
    this.energyCostPerHour = 5,
    this.spiritStoneCostPerSession = 0,
    this.experienceCount = 0,
  }) : assert(day >= 0),
       assert(hours >= 1 && hours <= 8),
       assert(constitution >= 0 && comprehension >= 0),
       assert(environmentQuality >= 0 && environmentQuality <= 100),
       assert(insightRoll >= 0 && insightRoll < 10000),
       assert(realmDailyCap > 0),
       assert(experienceCount >= 0);

  final int day;
  final int hours;
  final int constitution;
  final int comprehension;
  final int environmentQuality;
  final int insightRoll;
  final CultivationTechnique? technique;
  final int realmDailyCap;
  final int energyCostPerHour;
  final int spiritStoneCostPerSession;
  final int experienceCount;
}

class CultivationResult {
  const CultivationResult({
    required this.state,
    required this.gainedExperience,
    required this.energySpent,
    required this.spiritStonesSpent,
    required this.insight,
    required this.insightChance,
    required this.technique,
    required this.message,
  });

  final CultivationState state;
  final int gainedExperience;
  final int energySpent;
  final int spiritStonesSpent;
  final bool insight;
  final int insightChance;
  final CultivationTechnique? technique;
  final String message;
}

class BreakthroughResult {
  const BreakthroughResult({
    required this.state,
    required this.success,
    required this.successChance,
    required this.message,
  });
  final CultivationState state;
  final bool success;
  final int successChance;
  final String message;
}

class CultivationEngine {
  const CultivationEngine();
  int requiredBreakthroughProgress(CultivationState state) =>
      100 + state.realm.index * 150 + state.realmStage * 100;

  BreakthroughResult attemptBreakthrough({
    required CultivationState current,
    required int day,
    required int comprehension,
    required int constitution,
    required int roll,
    int energyCost = 40,
    int spiritStoneCost = 3,
  }) {
    if (day < current.lastPracticeDay) throw StateError('纪年不能倒退，突破未结算');
    if (roll < 0 || roll >= 100) throw ArgumentError.value(roll, 'roll');
    final required = requiredBreakthroughProgress(current);
    if (current.realmProgress < required) throw StateError('修为积累不足，尚未达到突破条件');
    if (current.energy < energyCost) throw StateError('精力不足，无法承受突破');
    if (current.spiritStones < spiritStoneCost) throw StateError('灵石不足，无法稳定突破');
    final techniqueBonus = (current.technique?.effectiveBonusPercent ?? 0) ~/ 2;
    final chance = (40 + comprehension * 2 ~/ 5 + constitution ~/ 5 +
        techniqueBonus - current.realm.index * 4 - current.realmStage * 3)
        .clamp(5, 95).toInt();
    final success = roll < chance;
    var nextRealm = current.realm;
    var nextStage = current.realmStage;
    if (success) {
      if (current.realmStage < 3) {
        nextStage++;
      } else if (current.realm.index < CultivationRealm.values.length - 1) {
        nextRealm = CultivationRealm.values[current.realm.index + 1];
        nextStage = 0;
      }
    }
    final next = current.copyWith(
      realm: nextRealm,
      realmStage: nextStage,
      realmProgress: success
          ? 0
          : (current.realmProgress - (required ~/ 10)).clamp(0, current.realmProgress).toInt(),
      energy: current.energy - energyCost,
      spiritStones: current.spiritStones - spiritStoneCost,
      dailyExperience: 0,
      lastPracticeDay: day,
    );
    const stageNames = ['初期', '中期', '后期', '圆满'];
    return BreakthroughResult(
      state: next,
      success: success,
      successChance: chance,
      message: success
          ? '突破成功，境界提升至${nextRealm.chineseName}·${stageNames[nextStage]}。'
          : '突破失败，根基受到震荡，损失部分修为进度；可继续积累后再次尝试。',
    );
  }


  CultivationResult practice(CultivationState current, CultivationInput input) {
    if (input.day < current.lastPracticeDay) {
      throw StateError('纪年不能倒退，修炼未结算');
    }
    final dailyUsed = input.day == current.lastPracticeDay
        ? current.dailyExperience : 0;
    if (dailyUsed >= input.realmDailyCap) {
      return CultivationResult(
        state: current, gainedExperience: 0, energySpent: 0,
        spiritStonesSpent: 0, insight: false, insightChance: 0,
        technique: current.technique, message: '今日修为已达当前境界的修炼上限。',
      );
    }
    final energyCost = input.hours * input.energyCostPerHour;
    final stoneCost = input.spiritStoneCostPerSession;
    if (current.energy < energyCost) throw StateError('精力不足，无法完成本次修炼');
    if (current.spiritStones < stoneCost) throw StateError('灵石不足，无法维持聚灵修炼');

    final base = 25 * input.hours ~/ 4;
    final rootBonus = (input.constitution * 2).clamp(0, 100).toInt();
    final technique = input.technique ?? current.technique;
    final techniqueBonus = technique == null
        ? 0
        : technique.effectiveBonusPercent * technique.compatibility ~/ 100;
    final environmentBonus = input.environmentQuality ~/ 5;
    final rawGain = base * (100 + rootBonus) *
        (100 + techniqueBonus) * (100 + environmentBonus) ~/ 1000000;
    final remainingDaily = (input.realmDailyCap - dailyUsed).clamp(0, input.realmDailyCap).toInt();
    final gain = rawGain.clamp(0, remainingDaily).toInt();

    final insightChance = (input.comprehension * 50 +
        (technique?.proficiency ?? 0) ~/ 10 +
        input.environmentQuality * 15 + input.experienceCount * 25).clamp(0, 3500).toInt();
    final insight = input.insightRoll < insightChance;
    final updatedTechnique = technique?.improve(
      proficiencyGain: input.hours * (insight ? 35 : 12),
    );
    final next = current.copyWith(
      experience: current.experience + gain,
      energy: current.energy - energyCost,
      spiritStones: current.spiritStones - stoneCost,
      realmProgress: current.realmProgress + gain,
      dailyExperience: dailyUsed + gain,
      lastPracticeDay: input.day,
      insightCount: current.insightCount + (insight ? 1 : 0),
      technique: updatedTechnique,
      techniques: updatedTechnique == null
          ? current.techniques
          : [
              ...current.techniques.where((item) => item.id != updatedTechnique.id),
              updatedTechnique,
            ],
    );
    final message = gain == 0
        ? '今日修为已达当前境界的修炼上限。'
        : insight
            ? '修炼完成，获得 $gain 点修为，并有所顿悟。'
            : '修炼完成，获得 $gain 点修为。';
    return CultivationResult(
      state: next,
      gainedExperience: gain,
      energySpent: energyCost,
      spiritStonesSpent: stoneCost,
      insight: insight,
      insightChance: insightChance,
      technique: updatedTechnique,
      message: message,
    );
  }

  int insightChance({
    required int comprehension,
    required int techniqueProficiency,
    required int experienceCount,
    required int environmentQuality,
  }) => (comprehension * 50 + techniqueProficiency ~/ 10 +
      experienceCount * 25 + environmentQuality * 15).clamp(0, 3500).toInt();
}
