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

class CultivationTechnique {
  const CultivationTechnique({
    required this.id,
    required this.name,
    this.tier = 1,
    this.proficiency = 0,
    this.bonusPercent = 0,
    this.compatibility = 100,
    this.defects = const [],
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

  int get effectiveBonusPercent =>
      (bonusPercent + tier * 3 + proficiency ~/ 250).clamp(0, 80);

  CultivationTechnique improve({int proficiencyGain = 0, int? tier}) =>
      CultivationTechnique(
        id: id,
        name: name,
        tier: tier ?? this.tier,
        proficiency: (proficiency + proficiencyGain).clamp(0, 10000),
        bonusPercent: bonusPercent,
        compatibility: compatibility,
        defects: defects,
      );
}

class CultivationState {
  const CultivationState({
    this.experience = 0,
    this.energy = 100,
    this.spiritStones = 0,
    this.realm = CultivationRealm.mortal,
    this.realmProgress = 0,
    this.dailyExperience = 0,
    this.lastPracticeDay = -1,
    this.insightCount = 0,
  }) : assert(experience >= 0),
       assert(energy >= 0 && energy <= 100),
       assert(spiritStones >= 0),
       assert(realmProgress >= 0),
       assert(dailyExperience >= 0),
       assert(insightCount >= 0);

  final int experience;
  final int energy;
  final int spiritStones;
  final CultivationRealm realm;
  final int realmProgress;
  final int dailyExperience;
  final int lastPracticeDay;
  final int insightCount;

  CultivationState copyWith({
    int? experience,
    int? energy,
    int? spiritStones,
    CultivationRealm? realm,
    int? realmProgress,
    int? dailyExperience,
    int? lastPracticeDay,
    int? insightCount,
  }) => CultivationState(
    experience: experience ?? this.experience,
    energy: energy ?? this.energy,
    spiritStones: spiritStones ?? this.spiritStones,
    realm: realm ?? this.realm,
    realmProgress: realmProgress ?? this.realmProgress,
    dailyExperience: dailyExperience ?? this.dailyExperience,
    lastPracticeDay: lastPracticeDay ?? this.lastPracticeDay,
    insightCount: insightCount ?? this.insightCount,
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

class CultivationEngine {
  const CultivationEngine();

  CultivationResult practice(CultivationState current, CultivationInput input) {
    if (input.day < current.lastPracticeDay) {
      throw StateError('纪年不能倒退，修炼未结算');
    }
    final dailyUsed = input.day == current.lastPracticeDay
        ? current.dailyExperience : 0;
    final energyCost = input.hours * input.energyCostPerHour;
    final stoneCost = input.spiritStoneCostPerSession;
    if (current.energy < energyCost) throw StateError('精力不足，无法完成本次修炼');
    if (current.spiritStones < stoneCost) throw StateError('灵石不足，无法维持聚灵修炼');

    final base = 25 * input.hours ~/ 4;
    final rootBonus = (input.constitution * 2).clamp(0, 100);
    final technique = input.technique;
    final techniqueBonus = technique == null
        ? 0
        : technique.effectiveBonusPercent * technique.compatibility ~/ 100;
    final environmentBonus = input.environmentQuality ~/ 5;
    final rawGain = base * (100 + rootBonus) *
        (100 + techniqueBonus) * (100 + environmentBonus) ~/ 1000000;
    final remainingDaily = (input.realmDailyCap - dailyUsed).clamp(0, input.realmDailyCap);
    final gain = rawGain.clamp(0, remainingDaily);

    final insightChance = (input.comprehension * 8 +
        (technique?.proficiency ?? 0) ~/ 20 +
        input.environmentQuality * 2 + input.experienceCount * 15).clamp(0, 2500);
    final insight = input.insightRoll < insightChance;
    final updatedTechnique = technique == null
        ? null
        : technique.improve(proficiencyGain: input.hours * (insight ? 35 : 12));
    final next = current.copyWith(
      experience: current.experience + gain,
      energy: current.energy - energyCost,
      spiritStones: current.spiritStones - stoneCost,
      realmProgress: current.realmProgress + gain,
      dailyExperience: dailyUsed + gain,
      lastPracticeDay: input.day,
      insightCount: current.insightCount + (insight ? 1 : 0),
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
  }) => (comprehension * 8 + techniqueProficiency ~/ 20 +
      experienceCount * 15 + environmentQuality * 2).clamp(0, 2500);
}
