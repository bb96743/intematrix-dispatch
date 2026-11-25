import 'dart:io';

import 'package:dispatch_app/core/api.dart';
import 'package:dispatch_app/core/session.dart';
import 'package:dispatch_app/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_http.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = FakeHttpOverrides();

  setUpAll(loadChineseFont);

  /// 模拟 390×844 的手机屏
  Future<void> pumpApp(WidgetTester tester) async {
    // Session 是全局状态，逐个用例复位，避免上一个用例登录态残留
    Api.token = null;
    Session.loggedIn.value = false;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const DispatchApp());
    await tester.pump();
  }

  /// 假网络在一次事件循环后返回，pumpAndSettle 会漏掉这一拍，多泵几次
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pumpAndSettle();
  }

  Future<void> login(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FilledButton, '登录'));
    await settle(tester);
  }

  testWidgets('登录后进入领料页并展示配件', (tester) async {
    await pumpApp(tester);
    expect(find.text('上门维修 · 师傅端'), findsOneWidget);

    await login(tester);
    expect(find.text('配件领用'), findsOneWidget);
    expect(find.text('净水器安装支架'), findsOneWidget);
    expect(find.text('库存紧张'), findsOneWidget);
    expect(find.text('库存 50套'), findsOneWidget);
  });

  testWidgets('加入购物车并提交领用单', (tester) async {
    await pumpApp(tester);
    await login(tester);

    await tester.tap(find.text('加入').first);
    await tester.pump();
    expect(find.text('已选 1 项 · 1 件'), findsOneWidget);

    await tester.tap(find.text('提交领用单'));
    await tester.pumpAndSettle();
    expect(find.text('配件明细'), findsOneWidget);
    expect(find.text('¥45.00'), findsWidgets);

    await tester.tap(find.widgetWithText(FilledButton, '提交领用单').last);
    await tester.pumpAndSettle();
    expect(find.text('已提交，等待客服审核'), findsOneWidget);
    expect(find.textContaining('LY-20261125-009'), findsOneWidget);

    await tester.tap(find.text('继续领料'));
    await tester.pumpAndSettle();
    // 提交成功后购物车清空
    expect(find.text('提交领用单'), findsNothing);
  });

  testWidgets('切换核销：只允许核销本人手上的料', (tester) async {
    await pumpApp(tester);
    await login(tester);

    await tester.tap(find.text('核销'));
    await tester.pumpAndSettle();
    expect(find.text('现场用掉的料挂到工单，审核后计入材料费'), findsOneWidget);
    // 净水器支架 onHand = 0，不能核销
    expect(find.text('不可核销'), findsWidgets);
    expect(find.text('在手 6套'), findsOneWidget);

    await tester.tap(find.text('加入').first);
    await tester.pump();
    await tester.tap(find.text('提交核销单'));
    await tester.pumpAndSettle();
    expect(find.text('关联工单'), findsOneWidget);
    expect(find.textContaining('WO20261125001'), findsWidgets);
  });

  testWidgets('我的单据：列表与驳回详情', (tester) async {
    await pumpApp(tester);
    await login(tester);

    await tester.tap(find.text('我的单据'));
    await tester.pumpAndSettle();
    expect(find.text('LY-20261125-002'), findsOneWidget);
    expect(find.text('HX-20261125-001'), findsOneWidget);

    await tester.tap(find.text('TK-20261124-003'));
    await tester.pumpAndSettle();
    expect(find.text('驳回原因'), findsWidgets);
    expect(find.textContaining('已拆封'), findsWidgets);
  });

  testWidgets('我的页面展示师傅信息', (tester) async {
    await pumpApp(tester);
    await login(tester);

    await tester.tap(find.text('我的').last);
    await tester.pumpAndSettle();
    expect(find.text('刘海涛'), findsOneWidget);
    expect(find.text('工号 T002 · 武汉洪山区'), findsOneWidget);
    expect(find.text('4.70'), findsOneWidget);
  });
}
