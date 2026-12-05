import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/main.dart';

void main() {
  setUp(() {});
  testWidgets('player can open battle challenge and run it repeatedly', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const WandaoApp());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('万界征战 · 演武挑战'), 400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('万界征战 · 演武挑战'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('开始智能推演'));
    expect(find.text('开始智能推演'), findsOneWidget);
    await tester.tap(find.text('开始智能推演'));
    await tester.pumpAndSettle();

    expect(find.textContaining('挑战'), findsWidgets);
    expect(find.text('再次挑战（重新推演）'), findsOneWidget);

    await tester.tap(find.text('再次挑战（重新推演）'));
    await tester.pumpAndSettle();

    expect(find.text('战斗记录'), findsOneWidget);
  });
}
