import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/character.dart';
import 'package:wandao_changsheng/domain/core_game_repository.dart';
import 'package:wandao_changsheng/domain/dungeon.dart';
import 'package:wandao_changsheng/main.dart';

class _FakeCoreGameRepository extends CoreGameRepository {
  final List<Dungeon> archives = [];

  @override
  Future<List<Dungeon>> loadDungeons() async => List.unmodifiable(archives);

  @override
  Future<List<PlayerCharacter>> loadCharacters() async => const [];

  @override
  Future<PlayerCharacter?> preserveDungeonAndReward(
    Dungeon dungeon, {
    String? characterId,
    int experienceReward = 30,
  }) async {
    if (archives.any((item) => item.id == dungeon.id)) {
      throw StateError('duplicate archive');
    }
    archives.add(dungeon);
    return null;
  }

  @override
  Future<void> replaceDungeonsWithFusion(
    List<String> consumedIds,
    Dungeon fused,
  ) async {
    if (consumedIds.any((id) => !archives.any((item) => item.id == id))) {
      throw StateError('missing parent archive');
    }
    archives.removeWhere((item) => consumedIds.contains(item.id));
    archives.add(fused);
  }
}

void main() {
  late _FakeCoreGameRepository repository;

  setUp(() {
    repository = _FakeCoreGameRepository();
  });

  testWidgets('player can explore and preserve a generated world', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(WandaoApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('万道长生'), findsOneWidget);
    expect(find.text('尚未创建角色'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('探索随机秘境'), 300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('探索随机秘境'));
    await tester.pump();

    expect(find.textContaining('危险度：'), findsOneWidget);
    expect(find.text('保留秘境'), findsOneWidget);

    await tester.ensureVisible(find.text('保留秘境'));
    await tester.tap(find.text('保留秘境'));
    await tester.pumpAndSettle();

    expect(repository.archives, hasLength(1));
    await tester.scrollUntilVisible(
      find.text('世界档案（1）'), 400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('世界档案（1）'), findsOneWidget);
    expect(find.textContaining('秘境已纳入本地世界档案'), findsOneWidget);
  });

  testWidgets('fusion requires two archived worlds', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(WandaoApp(repository: repository));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('融合最近两处已保存秘境'), 400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('融合最近两处已保存秘境'));
    await tester.pumpAndSettle();

    expect(find.textContaining('融合需要至少两处已保存的秘境'), findsOneWidget);
  });
}
