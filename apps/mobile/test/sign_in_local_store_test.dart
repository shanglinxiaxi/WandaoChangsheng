import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:wandao_changsheng/domain/game_database.dart';
import 'package:wandao_changsheng/domain/game_inventory_repository.dart';
import 'package:wandao_changsheng/domain/game_inventory.dart';
import 'package:wandao_changsheng/domain/sign_in_local_store.dart';
import 'package:wandao_changsheng/domain/sign_in_service.dart';
import 'package:wandao_changsheng/domain/sqlite_sign_in_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GameDatabase database;
  late SignInLocalStore store;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    database = GameDatabase(testPath: inMemoryDatabasePath);
    final repository = SqliteSignInRepository(database: database);
    store = SignInLocalStore(
      repository: repository,
      inventory: GameInventoryRepository(database: database),
    );
  });

  tearDown(() async {
    await database.closeForTests();
  });

  test('sign-in persists lifetime count across store instances', () async {
    final first = await store.signIn(DateTime(2026, 12, 5));
    expect(first.state.totalDays, 1);
    final restored = await store.load();
    expect(restored.state.totalDays, 1);
    expect(restored.state.lastSignInDate, '2026-12-05');
  });

  test('same-day concurrent sign-in requests increment only once', () async {
    final results = await Future.wait([
      store.signIn(DateTime(2026, 12, 5, 9)),
      store.signIn(DateTime(2026, 12, 5, 10)),
      store.signIn(DateTime(2026, 12, 5, 11)),
    ]);
    expect(results.where((r) => r.result == SignInResult.success), hasLength(1));
    expect((await store.load()).state.totalDays, 1);
  });

  test('missed days preserve lifetime count and backwards date is rejected', () async {
    await store.signIn(DateTime(2026, 12, 1));
    await store.signIn(DateTime(2026, 12, 5));
    final backwards = await store.signIn(DateTime(2026, 12, 4));
    expect(backwards.result, SignInResult.clockMovedBackwards);
    expect((await store.load()).state.totalDays, 2);
  });

  test('claim and inventory ledger commit once and survive reload', () async {
    for (var day = 1; day <= 7; day++) {
      await store.signIn(DateTime(2026, 12, day));
    }
    final claimed = await store.claim('day_7');
    expect(claimed?.id, 'day_7');
    expect(await store.claim('day_7'), isNull);

    final restored = await store.load();
    expect(restored.state.claimedMilestoneIds, contains('day_7'));
    expect(restored.inventory['seed_bundle'], 1);
  });

  test('legacy preference save migrates into the shared game inventory', () async {
    SharedPreferences.setMockInitialValues({
      'wandao.sign_in.snapshot.v1': '{"schemaVersion":1,"state":{"schemaVersion":1,"totalDays":14,"lastSignInDate":"2026-12-05","claimedMilestoneIds":["day_1","day_3","day_7","day_14"]},"inventory":{"research_material":2}}',
    });
    final restored = await store.load();
    expect(restored.state.totalDays, 14);
    expect(restored.inventory['research_material'], 2);
    expect((await SharedPreferences.getInstance()).getString('wandao.sign_in.snapshot.v1'), isNull);
  });

  test('inventory changes are idempotent and cannot create negative balance', () async {
    final inventory = GameInventoryRepository(database: database);
    const grant = InventoryChange(itemId: 'research_material', delta: 3,
      sourceType: 'test', sourceId: 'grant-1');
    await inventory.apply(grant);
    await inventory.apply(grant);
    expect(await inventory.quantity('research_material'), 3);

    expect(
      () => inventory.apply(const InventoryChange(itemId: 'research_material',
        delta: -4, sourceType: 'test', sourceId: 'spend-1')),
      throwsStateError,
    );
    expect(await inventory.quantity('research_material'), 3);
  });
}
