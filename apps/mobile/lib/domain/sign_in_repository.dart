import 'sign_in_milestone.dart';
import 'sign_in_state.dart';

/// Persistence boundary for the sign-in ledger.
///
/// Implementations must persist the updated claim ledger and reward grant in
/// one database transaction. Returning false means neither side was committed.
abstract interface class SignInRepository {
  Future<SignInState> load();

  Future<void> saveSignIn(SignInState state);

  Future<bool> commitMilestoneClaim({
    required SignInState updatedState,
    required SignInMilestone milestone,
  });
}
