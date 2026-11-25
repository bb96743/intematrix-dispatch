import 'dart:io';

import 'package:dispatch_app/core/api.dart';
import 'package:dispatch_app/core/session.dart';
import 'package:dispatch_app/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_http.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = FakeHttpOverrides();

  setUpAll(loadChineseFont);

  const locationChannel = MethodChannel('tech.intematrix.dispatch/location');

  // 工单状态是可变假数据，逐个用例复位；定位通道给一个"权限被拒"的桩，
  // 用来验证师傅端在拿不到定位时会自动展开手动录入，而不是卡在转圈。
  setUp(() {
    FakeRouter.reset();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(locationChannel, (call) async {
      throw PlatformException(
        code: 'permission_denied',
        message: '未获得定位权限，可在系统设置里为「上门维修师傅端」开启定位',
      );
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(locationChannel, null);
  });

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

  /// 底部导航切页
  Future<void> goTab(WidgetTester tester, String label) async {
    await tester.tap(find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    ));
    await settle(tester);
  }

  // ---------------------------------------------------------------- 工单

  testWidgets('工单页展示待接单，接单后队列清空', (tester) async {
    await pumpApp(tester);
    await login(tester);

    expect(find.text('我的工单'), findsOneWidget);
    expect(find.text('WO20261125002'), findsOneWidget);
    expect(find.text('王强'), findsOneWidget);
    expect(find.textContaining('关山大道 21 号'), findsOneWidget);
    // 待接单队列只有一单，另一个进行中的不该出现在这里
    expect(find.text('WO20261125001'), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, '接单'));
    await settle(tester);

    expect(find.text('暂无待接工单'), findsOneWidget);

    await tester.tap(find.textContaining('进行中'));
    await settle(tester);
    expect(find.text('WO20261125002'), findsOneWidget);
    expect(find.text('已接单'), findsWidgets);
  });

  testWidgets('工单详情展示步骤、留证缺口与流转记录', (tester) async {
    await pumpApp(tester);
    await login(tester);

    await tester.tap(find.text('WO20261125002'));
    await settle(tester);

    expect(find.text('客户与地址'), findsOneWidget);
    // 字符串插值写漏花括号时，UI 上会出现 "Instance of 'Order'.xxx"，这条能兜住
    expect(find.textContaining('Instance of'), findsNothing);
    expect(find.textContaining('当前师傅 刘海涛'), findsOneWidget);
    expect(find.text('服务需求'), findsOneWidget);
    expect(find.text('完工留证'), findsOneWidget);
    expect(find.text('外机噪音大，开机 10 分钟停机'), findsOneWidget);
    // 留证一项都没做，缺口要列出来
    expect(find.textContaining('客户签名缺失'), findsOneWidget);

    // 时间轴在页面底部，ListView 懒构建，先滚下去
    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('流转记录'), findsOneWidget);
    expect(find.textContaining('按区域与技能派给刘海涛'), findsOneWidget);
    // 待接单状态只给接单/拒单
    expect(find.widgetWithText(FilledButton, '接单'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '拒单'), findsOneWidget);
  });

  testWidgets('出发后到位打卡，手动录入正常则可以直接开始服务', (tester) async {
    await pumpApp(tester);
    await login(tester);

    await tester.tap(find.textContaining('进行中'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, '出发'));
    await tester.pumpAndSettle();
    // 出发要二次确认，避免误触
    expect(find.text('确认出发？'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '已出发'));
    await settle(tester);

    // 已出发 → 卡片按钮变成到场打卡
    await tester.tap(find.widgetWithText(FilledButton, '到场打卡'));
    await tester.pumpAndSettle();
    expect(find.text('到场打卡'), findsWidgets);

    // 测试环境没有定位通道，点获取位置会失败并自动展开手动录入
    await tester.tap(find.widgetWithText(OutlinedButton, '获取当前位置'));
    await settle(tester);
    expect(find.textContaining('未获得定位权限'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), '114.402315');
    await tester.enterText(find.byType(TextField).at(1), '30.511286');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '提交打卡'));
    await settle(tester);

    expect(find.text('打卡成功'), findsOneWidget);
    expect(find.text('开始服务'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '开始服务'));
    await settle(tester);
    expect(find.text('服务中'), findsWidgets);
  });

  testWidgets('坐标偏离工单地址时判为异常，且不给「开始服务」', (tester) async {
    await pumpApp(tester);
    await login(tester);

    await tester.tap(find.textContaining('进行中'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, '出发'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '已出发'));
    await settle(tester);

    await tester.tap(find.widgetWithText(FilledButton, '到场打卡'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, '获取当前位置'));
    await settle(tester);

    // 差 0.02 度经度 ≈ 1.9km，必然超 500m
    await tester.enterText(find.byType(TextField).at(0), '114.422315');
    await tester.enterText(find.byType(TextField).at(1), '30.511286');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '提交打卡'));
    await settle(tester);

    expect(find.text('打卡异常'), findsOneWidget);
    expect(find.textContaining('超出 500 米'), findsOneWidget);
    // 异常未审核通过，不能直接开工
    expect(find.widgetWithText(FilledButton, '开始服务'), findsNothing);
    expect(find.textContaining('需客服审核通过'), findsOneWidget);
  });

  // ---------------------------------------------------------------- 领料

  testWidgets('登录后进入领料页并展示配件', (tester) async {
    await pumpApp(tester);
    expect(find.text('上门维修 · 师傅端'), findsOneWidget);

    await login(tester);
    await goTab(tester, '领料');
    expect(find.text('配件领用'), findsOneWidget);
    expect(find.text('净水器安装支架'), findsOneWidget);
    expect(find.text('库存紧张'), findsOneWidget);
    expect(find.text('库存 50套'), findsOneWidget);
  });

  testWidgets('加入购物车并提交领用单', (tester) async {
    await pumpApp(tester);
    await login(tester);
    await goTab(tester, '领料');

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
    await goTab(tester, '领料');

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
    // 下拉里只列本人未闭环的工单，核销挂单就是从这里选
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    expect(find.textContaining('WO20261125001'), findsWidgets);
    await tester.tap(find.textContaining('WO20261125001').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('WO20261125001'), findsWidgets);
  });

  // ---------------------------------------------------------------- 单据与我的

  testWidgets('我的单据：列表与驳回详情', (tester) async {
    await pumpApp(tester);
    await login(tester);
    await goTab(tester, '我的单据');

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
    await goTab(tester, '我的');

    expect(find.text('刘海涛'), findsOneWidget);
    expect(find.text('工号 T002 · 武汉洪山区'), findsOneWidget);
    expect(find.text('4.70'), findsOneWidget);
  });
}
