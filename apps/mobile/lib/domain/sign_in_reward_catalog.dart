import 'sign_in_milestone.dart';

/// Data-driven, one-time milestones. Rewards are supportive, not mandatory
/// progression gates; the game economy decides how rewardKey is granted.
class SignInRewardCatalog {
  const SignInRewardCatalog._();

  static const List<SignInMilestone> milestones = [
    SignInMilestone(id: 'day_1', days: 1, title: '初入万界',
      description: '启程纪念礼', rewardKey: 'starter_supply', quantity: 1),
    SignInMilestone(id: 'day_3', days: 3, title: '三日问道',
      description: '基础修炼补给', rewardKey: 'cultivation_supply', quantity: 1),
    SignInMilestone(id: 'day_7', days: 7, title: '一周有成',
      description: '培育材料礼', rewardKey: 'seed_bundle', quantity: 1),
    SignInMilestone(id: 'day_14', days: 14, title: '半月修行',
      description: '研究材料礼', rewardKey: 'research_material', quantity: 2),
    SignInMilestone(id: 'day_30', days: 30, title: '月行千里',
      description: '纪念外观', rewardKey: 'cosmetic_token', quantity: 1),
    SignInMilestone(id: 'day_60', days: 60, title: '道心渐坚',
      description: '伙伴培养补给', rewardKey: 'companion_supply', quantity: 2),
    SignInMilestone(id: 'day_100', days: 100, title: '百日同行',
      description: '纪念收藏', rewardKey: 'keepsake_token', quantity: 1),
    SignInMilestone(id: 'day_180', days: 180, title: '半年求索',
      description: '探索线索礼', rewardKey: 'exploration_clue', quantity: 1),
    SignInMilestone(id: 'day_365', days: 365, title: '一年长伴',
      description: '年度纪念', rewardKey: 'anniversary_token', quantity: 1),
    SignInMilestone(id: 'day_500', days: 500, title: '五百日记',
      description: '专属称号凭证', rewardKey: 'title_token', quantity: 1),
    SignInMilestone(id: 'day_1000', days: 1000, title: '千日不辍',
      description: '终极纪念收藏', rewardKey: 'legacy_relic', quantity: 1),
  ];

  static List<SignInMilestone> reached(int totalDays) =>
      milestones.where((item) => item.days <= totalDays).toList(growable: false);

  static SignInMilestone? next(int totalDays) {
    for (final milestone in milestones) {
      if (milestone.days > totalDays) return milestone;
    }
    return null;
  }
}
