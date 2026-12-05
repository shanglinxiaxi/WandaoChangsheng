import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wandao_changsheng/domain/game_database.dart';
import 'package:wandao_changsheng/domain/core_game_repository.dart';
import 'package:wandao_changsheng/main.dart';

Future<void> _pumpInitialLoad(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late GameDatabase testDatabase;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    testDatabase = GameDatabase(testPath: inMemoryDatabasePath);
    await testDatabase.database;
  });

  tearDown(() async {
    await testDatabase.closeForTests();
  });

  testWidgets('player can explore and preserve a generated world', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(WandaoApp(
      repository: CoreGameRepository(database: testDatabase),
    ));
    await _pumpInitialLoad(tester);

    expect(find.text('万道长生'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('探索随机秘境'), 300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('探索随机秘境'), findsOneWidget);

    await tester.ensureVisible(find.text('探索随机秘境'));
    await tester.tap(find.text('探索随机秘境'));
    await tester.pump();

    expect(find.textContaining('危险度：'), findsOneWidget);
    expect(find.text('保留秘境'), findsOneWidget);

    await tester.ensureVisible(find.text('保留秘境'));
    await tester.tap(find.text('保留秘境'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    await tester.scrollUntilVisible(
      find.text('世界档案（1）'), 400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('世界档案（1）'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('秘境已纳入'), 250, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('秘境已纳入'), findsOneWidget);
  });

  testWidgets('fusion requires two archived worlds', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(WandaoApp(
      repository: CoreGameRepository(database: testDatabase),
    ));
    await _pumpInitialLoad(tester);
    await tester.scrollUntilVisible(
      find.text('融合最近两处已保存秘境'), 400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('融合最近两处已保存秘境'));
    await tester.tap(find.text('融合最近两处已保存秘境'));
    await tester.pump();

    await tester.scrollUntilVisible(find.textContaining('融合需要至少两处已保存的秘境'), 250, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('融合需要至少两处已保存的秘境'), findsOneWidget);
  });
}
