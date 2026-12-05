import 'game_inventory_repository.dart';
import 'sign_in_milestone.dart';
import 'sign_in_service.dart';
import 'sign_in_state.dart';
import 'sqlite_sign_in_repository.dart';

class SignInSnapshot {
  const SignInSnapshot({required this.state, required this.inventory});
  final SignInState state;
  final Map<String, int> inventory;
}

/// Facade over the shared SQLite game database. Sign-in claims and inventory
/// grants are committed in one SQLite transaction with an idempotency ledger.
class SignInLocalStore {
  SignInLocalStore({SqliteSignInRepository? repository,
    GameInventoryRepository? inventory})
      : _repository = repository ?? SqliteSignInRepository(),
        _inventory = inventory ?? GameInventoryRepository();

  final SqliteSignInRepository _repository;
  final GameInventoryRepository _inventory;

  Future<SignInSnapshot> load() async {
    final state = await _repository.load();
    final entries = await _inventory.load();
    return SignInSnapshot(
      state: state,
      inventory: {for (final entry in entries) entry.item.id: entry.quantity},
    );
  }

  Future<SignInOutcome> signIn(DateTime now) =>
      _repository.signInAtomically(now);

  Future<SignInMilestone?> claim(String milestoneId) async {
    final state = await _repository.load();
    final claim = const SignInService().claimMilestone(state, milestoneId);
    final milestone = claim.milestone;
    if (milestone == null) return null;
    final committed = await _repository.commitMilestoneClaim(
      updatedState: claim.state,
      milestone: milestone,
    );
    return committed ? milestone : null;
  }
}
