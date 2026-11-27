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
  const cameraChannel = MethodChannel('tech.intematrix.dispatch/camera');
  const systemChannel = MethodChannel('tech.intematrix.dispatch/system');
  const storeChannel = MethodChannel('tech.intematrix.dispatch/store');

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
    // 默认模拟"本机没有相机"，需要拍照的用例再单独换成返回图片字节
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(cameraChannel, (call) async {
      throw PlatformException(code: 'no_camera', message: '本机没有可用的相机应用');
    });
    // 本地存储：测试环境没有原生实现，返回"没存过"，写入按成功处理
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storeChannel, (call) async {
      if (call.method == 'get') {
        return null;
      }
      return true;
    });
    // 系统能力：模拟没有地图应用 / 拨号盘不可用，验证页面给出可操作提示
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(systemChannel, (call) async {
      switch (call.method) {
        case 'openMap':
          throw PlatformException(
            code: 'no_map_app',
            message: '本机没有安装地图应用，请复制地址后手动导航',
          );
        case 'dial':
          throw PlatformException(code: 'unavailable', message: '无法打开拨号盘');
        default:
          return null;
      }
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(locationChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(cameraChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(systemChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storeChannel, null);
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

  /// 合成水印、导出签名这类活儿走引擎的真实线程，pump 推进的是假时钟，
  /// 必须让出一段真实时间再补几帧，否则一直停在"导出中"。
  Future<void> settleAsync(WidgetTester tester, [int ms = 800]) async {
    await tester.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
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

  testWidgets('工单详情可拨号与导航，缺少系统能力时给出可操作提示', (tester) async {
    await pumpApp(tester);
    await login(tester);

    await tester.tap(find.text('WO20261125002'));
    await settle(tester);

    // 客户卡片上要能直接拨号，地址上要能直接导航，不用先复制再切 App
    expect(find.text('拨号'), findsOneWidget);
    expect(find.text('导航'), findsOneWidget);

    // 测试环境模拟"没有拨号盘"，应该提示而不是静默失败。
    // 注意不能用 settle：它会推进到 SnackBar 自动消失，什么都断言不到。
    await tester.tap(find.text('拨号'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('无法打开拨号盘'), findsOneWidget);

    // 地址卡片在首屏下方，先滚到可见再点
    await tester.ensureVisible(find.text('导航'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('导航'));
    // 复制兜底有 1 秒超时，上一条 SnackBar 还要先退场，多给几帧
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    // 调不起地图时要给出可操作提示（地址能复制时还会顺带说明已复制）
    expect(find.textContaining('本机没有安装地图应用'), findsOneWidget);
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

  // ---------------------------------------------------------------- 留证

  /// 出发 → 手动打卡 → 开始服务，把工单推到「服务中」，留证三项才可操作
  Future<void> enterService(WidgetTester tester) async {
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
    await tester.enterText(find.byType(TextField).at(0), '114.402315');
    await tester.enterText(find.byType(TextField).at(1), '30.511286');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '提交打卡'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, '开始服务'));
    await settle(tester);
    expect(find.text('服务中'), findsWidgets);

    // 列表页只是状态变了，点进详情才能操作留证
    await tester.tap(find.text('WO20261125001'));
    await settle(tester);
    final detailScroll = find.descendant(
      of: find.byType(RefreshIndicator),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(find.text('完工留证'), 180, scrollable: detailScroll);
    await tester.pumpAndSettle();
    expect(find.text('完工留证'), findsOneWidget);
  }

  testWidgets('服务中打开照片墙，没有相机时给出可操作的提示', (tester) async {
    await pumpApp(tester);
    await login(tester);
    await enterService(tester);

    // 留证卡片上的快捷入口
    expect(find.text('拍照'), findsOneWidget);
    await tester.tap(find.text('拍照'));
    await settle(tester);

    expect(find.text('过程照片'), findsOneWidget);
    expect(find.text('还没有安装前照片'), findsOneWidget);
    expect(find.textContaining('水印自动写入工单号'), findsOneWidget);

    // 相机不可用时应当提示而不是卡在转圈，按钮要能再点
    await tester.tap(find.widgetWithText(FilledButton, '拍摄安装前照片'));
    await settle(tester);
    expect(find.textContaining('本机没有可用的相机'), findsOneWidget);
    expect(find.text('拍摄安装前照片'), findsOneWidget);
  });

  testWidgets('收费登记后工单金额与留证状态同步更新', (tester) async {
    await pumpApp(tester);
    await login(tester);
    await enterService(tester);

    await tester.tap(find.text('登记收费'));
    await settle(tester);

    expect(find.text('收费登记'), findsOneWidget);
    // 工单上已有上门费 50、材料费 30
    expect(find.text('¥80.00'), findsWidgets);
    expect(find.text('现金收款'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '60');
    await tester.pump();
    expect(find.text('确认收款 ¥90.00'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '确认收款 ¥90.00'));
    await settle(tester);

    // 回到详情，收款行变成已收款，金额同步
    expect(find.textContaining('现金 刘海涛'), findsOneWidget);
    expect(find.textContaining('已收款'), findsWidgets);
    expect(find.text('¥90.00'), findsWidgets);
  });

  testWidgets('客户手写签名后详情显示已签署', (tester) async {
    await pumpApp(tester);
    await login(tester);
    await enterService(tester);

    await tester.tap(find.text('客户签名').last);
    await settle(tester);

    expect(find.text('签名区'), findsOneWidget);
    // 只填姓名不算签名，必须真的手写
    await tester.tap(find.widgetWithText(FilledButton, '确认并提交签名'));
    await settle(tester);
    expect(find.textContaining('手写签名'), findsOneWidget);

    final hint = find.text('请客户在此签名');
    final start = tester.getCenter(hint);
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const Offset(50, 8));
    await gesture.moveBy(const Offset(45, -6));
    await gesture.moveBy(const Offset(38, 12));
    await gesture.up();
    await tester.pump();

    expect(find.text('请客户在此签名'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, '确认并提交签名'));
    await settleAsync(tester);

    expect(find.text('已签署'), findsWidgets);
    expect(find.textContaining('李文静'), findsWidgets);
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

  // ---------------------------------------------------------------- 收入

  testWidgets('收入页按月展示结算单、逐单提成与锁定状态', (tester) async {
    await pumpApp(tester);
    await login(tester);
    await goTab(tester, '收入');

    expect(find.text('我的收入'), findsOneWidget);
    expect(find.text('2026 年 11 月应发提成'), findsOneWidget);
    expect(find.text('¥56.50'), findsOneWidget);
    expect(find.text('待确认'), findsOneWidget);
    // 逐单明细要看得到基数和费率，师傅才好核对
    expect(find.text('WO20261115001'), findsOneWidget);
    expect(find.text('基数 ¥95.00 · 30%'), findsOneWidget);
    expect(find.text('基数 ¥100.00 · 28%'), findsOneWidget);

    // 已确认的上一月：金额锁定，不再给申诉入口
    await tester.tap(find.text('2026-10'));
    await settle(tester);
    expect(find.text('2026 年 10 月应发提成'), findsOneWidget);
    expect(find.text('已确认'), findsOneWidget);
    expect(find.text('金额已锁定'), findsWidgets);
    expect(find.textContaining('财务已确认'), findsOneWidget);
    expect(find.text('有异议'), findsNothing);
  });

  testWidgets('对明细提申诉后卡片显示待处理与理由', (tester) async {
    await pumpApp(tester);
    await login(tester);
    await goTab(tester, '收入');

    await tester.tap(find.text('有异议').first);
    await settle(tester);
    expect(find.text('提申诉'), findsOneWidget);

    // 空理由不能提交，提示要说清为什么要填
    await tester.tap(find.widgetWithText(FilledButton, '提交申诉'));
    await settle(tester);
    expect(find.textContaining('请填写异议说明'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '客户另付打孔费 15 元，基数应为 110 元');
    await tester.tap(find.widgetWithText(FilledButton, '提交申诉'));
    await settle(tester);

    expect(find.text('申诉待处理'), findsWidgets);
    expect(find.textContaining('客户另付打孔费 15 元'), findsWidgets);
    // 申诉数同步到单头，提醒客服处理完再确认
    expect(find.textContaining('有 1 笔申诉待客服处理'), findsOneWidget);
  });

  testWidgets('我的页面可以进收入页', (tester) async {
    await pumpApp(tester);
    await login(tester);
    await goTab(tester, '我的');

    await tester.tap(find.text('我的收入'));
    await settle(tester);
    expect(find.text('2026 年 11 月应发提成'), findsOneWidget);
  });

  testWidgets('我的页面展示师傅信息', (tester) async {
    await pumpApp(tester);
    await login(tester);
    await goTab(tester, '我的');

    expect(find.text('刘海涛'), findsOneWidget);
    expect(find.text('工号 T002 · 武汉洪山区'), findsOneWidget);
    expect(find.text('4.70'), findsOneWidget);
    // 交付时要能核对安装包版本
    expect(find.textContaining('版本'), findsOneWidget);
  });

  // ---------------------------------------------------------------- 修改密码

  Future<void> openChangePassword(WidgetTester tester) async {
    await goTab(tester, '我的');
    await tester.tap(find.text('修改密码'));
    await settle(tester);
  }

  Future<void> fillPassword(WidgetTester tester, String oldPwd, String pwd, String confirm) async {
    await tester.enterText(find.byType(TextField).at(0), oldPwd);
    await tester.enterText(find.byType(TextField).at(1), pwd);
    await tester.enterText(find.byType(TextField).at(2), confirm);
    await tester.tap(find.widgetWithText(FilledButton, '确认修改'));
    await settle(tester);
  }

  testWidgets('改密码会拦住弱口令与两次不一致', (tester) async {
    await pumpApp(tester);
    await login(tester);
    await openChangePassword(tester);

    // 纯数字：复杂度不达标
    await fillPassword(tester, 'Tech@123', '12345678', '12345678');
    expect(find.text('新密码需同时包含字母和数字'), findsOneWidget);

    // 两次不一致
    await fillPassword(tester, 'Tech@123', 'Newpass123', 'Newpass124');
    expect(find.text('两次输入的新密码不一致'), findsOneWidget);

    // 长度不足
    await fillPassword(tester, 'Tech@123', 'Abc1234', 'Abc1234');
    expect(find.text('新密码长度需 8-32 位'), findsOneWidget);
  });

  testWidgets('原密码错误时提示后端文案', (tester) async {
    await pumpApp(tester);
    await login(tester);
    await openChangePassword(tester);

    await fillPassword(tester, 'WrongPass1', 'Newpass123', 'Newpass123');
    expect(find.text('原密码不正确'), findsOneWidget);
    // 失败不关闭弹层，用户可以直接改
    expect(find.text('确认修改'), findsOneWidget);
  });

  testWidgets('改密成功后提示重新登录并回登录页', (tester) async {
    await pumpApp(tester);
    await login(tester);
    await openChangePassword(tester);

    await fillPassword(tester, 'Tech@123', 'Newpass123', 'Newpass123');
    expect(find.text('密码已修改'), findsOneWidget);
    expect(find.textContaining('当前登录已失效'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '去登录'));
    // 本地存储桥接在测试里走真实异步，需要让出一段真实时间再补帧
    await settleAsync(tester, 200);

    // 回到登录页，且本地 token 已清
    expect(find.widgetWithText(FilledButton, '登录'), findsOneWidget);
    expect(Api.token, isNull);
  });
}
