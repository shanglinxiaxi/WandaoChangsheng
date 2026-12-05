import 'sign_in_calendar.dart';
import 'sign_in_reward_catalog.dart';
import 'sign_in_state.dart';
import 'sign_in_milestone.dart';

enum SignInResult { success, alreadySignedToday, clockMovedBackwards }

class SignInOutcome {
  const SignInOutcome({required this.result, required this.state});
  final SignInResult result;
  final SignInState state;
}

class SignInClaim {
  const SignInClaim({required this.state, required this.milestone});
  final SignInState state;
  final SignInMilestone? milestone;
}

/// Pure domain service. Persistence and inventory mutation must be committed
/// together by the repository layer to guarantee exactly-once reward delivery.
class SignInService {
  const SignInService();

  SignInOutcome signIn(SignInState current, DateTime now) {
    final today = SignInCalendar.dateOnly(now);
    final todayKey = SignInCalendar.dateKey(today);
    final lastKey = current.lastSignInDate;

    if (lastKey != null) {
      final lastDate = DateTime.tryParse(lastKey);
      if (lastDate == null) {
        return SignInOutcome(result: SignInResult.clockMovedBackwards,
          state: current);
      }
      if (SignInCalendar.isSameDay(today, lastDate)) {
        return SignInOutcome(result: SignInResult.alreadySignedToday,
          state: current);
      }
      if (today.isBefore(SignInCalendar.dateOnly(lastDate))) {
        return SignInOutcome(result: SignInResult.clockMovedBackwards,
          state: current);
      }
    }

    return SignInOutcome(
      result: SignInResult.success,
      state: SignInState(
        schemaVersion: current.schemaVersion,
        totalDays: current.totalDays + 1,
        lastSignInDate: todayKey,
        claimedMilestoneIds: current.claimedMilestoneIds,
      ),
    );
  }

  SignInClaim claimMilestone(SignInState current, String milestoneId) {
    final milestone = SignInRewardCatalog.milestones
        .where((item) => item.id == milestoneId)
        .firstOrNull;
    if (milestone == null ||
        milestone.days > current.totalDays ||
        current.claimedMilestoneIds.contains(milestoneId)) {
      return SignInClaim(state: current, milestone: null);
    }
    final claims = [...current.claimedMilestoneIds, milestoneId];
    return SignInClaim(
      state: SignInState(
        schemaVersion: current.schemaVersion,
        totalDays: current.totalDays,
        lastSignInDate: current.lastSignInDate,
        claimedMilestoneIds: claims,
      ),
      milestone: milestone,
    );
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull {
    final iterator = this.iterator;
    return iterator.moveNext() ? iterator.current : null;
  }
}
