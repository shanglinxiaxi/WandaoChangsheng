import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wandao_changsheng/domain/cultivation_repository.dart';
import 'package:wandao_changsheng/domain/cultivation_system.dart';
import 'package:wandao_changsheng/domain/game_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GameDatabase database;
  late CultivationRepository repository;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    database = GameDatabase(testPath: inMemoryDatabasePath);
    repository = CultivationRepository(database: database);
  });

  tearDown(() async => database.closeForTests());

  test('cultivation state and technique mastery survive reload', () async {
    const state = CultivationState(
      experience: 250,
      energy: 60,
      spiritStones: 7,
      insightCount: 3,
      lastPracticeDay: 12,
      dailyExperience: 40,
      technique: CultivationTechnique(
        id: 'art-1',
        name: '青木吐纳诀',
        tier: 2,
        proficiency: 780,
        bonusPercent: 12,
        compatibility: 90,
        defects: ['耗神'],
      ),
    );
    await repository.save('person-1', state);
    final restored = await repository.load('person-1');
    expect(restored, isNotNull);
    expect(restored!.experience, 250);
    expect(restored.energy, 60);
    expect(restored.insightCount, 3);
    expect(restored.technique!.name, '青木吐纳诀');
    expect(restored.technique!.proficiency, 780);
    expect(restored.technique!.defects, ['耗神']);
  });
}
