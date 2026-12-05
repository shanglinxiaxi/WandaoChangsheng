import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/beginner_guide_page.dart';

void main() {
  testWidgets('beginner guide explains core actions and current save limits',
      (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: BeginnerGuidePage()));
    await tester.pumpAndSettle();

    expect(find.text('新手操作指引'), findsOneWidget);
    expect(find.text('一、认识主界面'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('九、离线与存档说明'), 300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('九、离线与存档说明'));
    await tester.tap(find.text('九、离线与存档说明'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.textContaining('人物成长、势力基础数据'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('人物成长、势力基础数据'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('战斗记录'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('战斗记录'), findsOneWidget);
  });
}
