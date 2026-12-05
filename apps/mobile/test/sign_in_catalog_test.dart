import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/sign_in_reward_catalog.dart';
import 'package:wandao_changsheng/domain/sign_in_reward_policy.dart';

void main() {
  test('milestones are strictly increasing and have unique identifiers', () {
    final milestones = SignInRewardCatalog.milestones;
    expect(milestones, isNotEmpty);
    expect(milestones.map((item) => item.id).toSet().length,
        milestones.length);
    for (var index = 1; index < milestones.length; index++) {
      expect(milestones[index].days, greaterThan(milestones[index - 1].days));
    }
  });

  test('every built-in reward respects economy policy', () {
    for (final milestone in SignInRewardCatalog.milestones) {
      expect(SignInRewardPolicy.isValid(milestone), isTrue,
          reason: milestone.id);
    }
  });

  test('next milestone advances from lifetime total and then ends cleanly', () {
    expect(SignInRewardCatalog.next(0)?.id, 'day_1');
    expect(SignInRewardCatalog.next(30)?.id, 'day_60');
    expect(SignInRewardCatalog.next(1000), isNull);
    expect(SignInRewardCatalog.reached(7).map((item) => item.id),
        ['day_1', 'day_3', 'day_7']);
  });
}
