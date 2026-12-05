import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../lib/domain/sign_in_local_store.dart';
import '../lib/domain/sign_in_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('successful sign-in persists lifetime count across store instances', () async {
    final firstStore = SignInLocalStore();
    final first = await firstStore.signIn(DateTime(2026, 12, 5));
    expect(first.state.totalDays, 1);

    final restored = await SignInLocalStore().load();
    expect(restored.state.totalDays, 1);
    expect(restored.state.lastSignInDate, '2026-12-05');
  });

  test('same-day repeated sign-in does not increase saved total', () async {
    final store = SignInLocalStore();
    await store.signIn(DateTime(2026, 12, 5, 9));
    final duplicate = await store.signIn(DateTime(2026, 12, 5, 23, 59));

    expect(duplicate.result, SignInResult.alreadySignedToday);
    expect((await store.load()).state.totalDays, 1);
  });

  test('claim ledger and inventory are restored from one snapshot', () async {
    final store = SignInLocalStore();
    // Reach the first milestone through a valid sequence of calendar days.
    for (var day = 1; day <= 7; day++) {
      await store.signIn(DateTime(2026, 12, day));
    }
    final claimed = await store.claim('day_7');
    expect(claimed?.id, 'day_7');

    final restored = await SignInLocalStore().load();
    expect(restored.state.claimedMilestoneIds, contains('day_7'));
    expect(restored.inventory['seed_bundle'], 1);

    // A second claim cannot duplicate the inventory grant.
    expect(await store.claim('day_7'), isNull);
    expect((await store.load()).inventory['seed_bundle'], 1);
  });
}
