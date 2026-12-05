import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/sign_in_service.dart';
import 'package:wandao_changsheng/domain/sign_in_state.dart';

void main() {
  const service = SignInService();

  group('permanent cumulative sign-in', () {
    test('first sign-in increments lifetime count', () {
      final result = service.signIn(const SignInState(), DateTime(2026, 1, 1));
      expect(result.result, SignInResult.success);
      expect(result.state.totalDays, 1);
      expect(result.state.lastSignInDate, '2026-01-01');
    });

    test('same calendar day cannot increment twice', () {
      const state = SignInState(totalDays: 8, lastSignInDate: '2026-01-01');
      final result = service.signIn(state, DateTime(2026, 1, 1, 23, 59));
      expect(result.result, SignInResult.alreadySignedToday);
      expect(result.state.totalDays, 8);
    });

    test('missed days do not reset or subtract lifetime count', () {
      const state = SignInState(totalDays: 8, lastSignInDate: '2026-01-01');
      final result = service.signIn(state, DateTime(2026, 1, 9));
      expect(result.result, SignInResult.success);
      expect(result.state.totalDays, 9);
    });

    test('moving local clock backwards is rejected', () {
      const state = SignInState(totalDays: 8, lastSignInDate: '2026-01-10');
      final result = service.signIn(state, DateTime(2026, 1, 9));
      expect(result.result, SignInResult.clockMovedBackwards);
      expect(result.state.totalDays, 8);
    });

    test('malformed last date fails closed', () {
      const state = SignInState(totalDays: 8, lastSignInDate: 'not-a-date');
      final result = service.signIn(state, DateTime(2026, 1, 9));
      expect(result.result, SignInResult.clockMovedBackwards);
      expect(result.state, same(state));
    });
  });

  group('milestone claims', () {
    test('eligible milestone can be claimed once', () {
      const state = SignInState(totalDays: 7);
      final first = service.claimMilestone(state, 'day_7');
      expect(first.milestone?.id, 'day_7');
      expect(first.state.claimedMilestoneIds, contains('day_7'));

      final second = service.claimMilestone(first.state, 'day_7');
      expect(second.milestone, isNull);
      expect(second.state.claimedMilestoneIds, ['day_7']);
    });

    test('future and unknown milestones cannot be claimed', () {
      const state = SignInState(totalDays: 6);
      expect(service.claimMilestone(state, 'day_7').milestone, isNull);
      expect(service.claimMilestone(state, 'not_real').milestone, isNull);
    });
  });

  test('state survives serialization without resetting progress', () {
    const state = SignInState(
      totalDays: 365,
      lastSignInDate: '2026-12-05',
      claimedMilestoneIds: ['day_1', 'day_365'],
    );
    final restored = SignInState.fromJson(state.toJson());
    expect(restored.totalDays, 365);
    expect(restored.lastSignInDate, '2026-12-05');
    expect(restored.claimedMilestoneIds, ['day_1', 'day_365']);
  });
}
