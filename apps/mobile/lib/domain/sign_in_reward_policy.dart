import 'sign_in_milestone.dart';

/// Sign-in rewards must remain optional accelerators or commemorative items.
/// Direct levels, permanent combat multipliers and exclusive progression keys
/// are deliberately excluded from the allowed reward vocabulary.
class SignInRewardPolicy {
  const SignInRewardPolicy._();

  static const Set<String> allowedRewardKeys = {
    'starter_supply',
    'cultivation_supply',
    'seed_bundle',
    'research_material',
    'cosmetic_token',
    'companion_supply',
    'keepsake_token',
    'exploration_clue',
    'anniversary_token',
    'title_token',
    'legacy_relic',
  };

  static bool isValid(SignInMilestone milestone) =>
      milestone.id.trim().isNotEmpty &&
      milestone.days > 0 &&
      milestone.quantity > 0 &&
      milestone.quantity <= 10 &&
      allowedRewardKeys.contains(milestone.rewardKey);
}
