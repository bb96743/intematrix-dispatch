import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

/// 在 widget test 里接管 dart:io 的 HTTP，让页面走真实代码路径但不依赖后端。
class FakeHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _FakeClient();
}

class _FakeClient implements HttpClient {
  @override
  Duration? connectionTimeout;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async => _FakeRequest(method, url);

  @override
  Future<HttpClientRequest> postUrl(Uri url) async => _FakeRequest('POST', url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

class _FakeRequest implements HttpClientRequest {
  _FakeRequest(this.method, this.uri);

  @override
  final String method;

  @override
  final Uri uri;

  final _FakeHeaders _headers = _FakeHeaders();
  final BytesBuilder _body = BytesBuilder();

  @override
  HttpHeaders get headers => _headers;

  @override
  void add(List<int> data) => _body.add(data);

  @override
  Future<HttpClientResponse> close() async {
    final text = utf8.decode(_body.takeBytes(), allowMalformed: true);
    final payload = FakeRouter.handle(method, uri, text);
    return _FakeResponse(utf8.encode(jsonEncode(payload)), status: 200);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHeaders implements HttpHeaders {
  final Map<String, String> _map = {};

  @override
  ContentType? contentType;

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _map[name.toLowerCase()] = '$value';
  }

  @override
  void forEach(void Function(String name, List<String> values) action) {
    _map.forEach((k, v) => action(k, [v]));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeResponse extends Stream<List<int>> implements HttpClientResponse {
  _FakeResponse(this.bytes, {required this.status});

  final List<int> bytes;

  final int status;

  @override
  int get statusCode => status;

  @override
  HttpHeaders get headers => _FakeHeaders();

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.value(bytes).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

Map<String, dynamic> _ok(dynamic data) => {'code': 0, 'message': 'ok', 'data': data};

/// 假数据：覆盖库存紧张、在手数量、三种单据与驳回原因
class FakeRouter {
  /// 工单状态是可变的：接单 / 出发 / 打卡 / 开始服务会真的改状态，
  /// 这样页面刷新后能验证"待接单队列确实清空了"，而不是只看一次接口返回。
  static final Map<String, Map<String, dynamic>> orderStore = _seedOrders();

  static Map<String, Map<String, dynamic>> _seedOrders() => {
        '5001': _order('5001', 'WO20261125001', '李文静', '138****6621', 'ACCEPTED', '已接单',
            address: '珞喻路 100 号光谷国际 3 单元 802'),
        '5002': _order('5002', 'WO20261125002', '王强', '139****3308', 'DISPATCHED', '已派',
            address: '关山大道 21 号保利时代 5 栋 1801',
            productType: '空调',
            remark: '外机噪音大，开机 10 分钟停机'),
        '5005': _order('5005', 'WO20261123005', '陈慧', '137****9912', 'COMPLETED', '已完成',
            address: '民族大道 199 号金地格林 6 栋 302'),
      };

  /// 每个用例前复位，避免上一个用例接单后的状态串到下一个
  static void reset() {
    orderStore
      ..clear()
      ..addAll(_seedOrders());
    checkinStore.clear();
    evidenceStore.clear();
    settlementStore
      ..clear()
      ..addAll(_seedSettlements());
    lastCheckin = null;
  }

  /// 结算假数据：11 月待确认（两单，可申诉）、10 月已确认（冒烟「锁定」分支）
  static final Map<String, Map<String, dynamic>> settlementStore = _seedSettlements();

  static Map<String, Map<String, dynamic>> _seedSettlements() => {
        '9001': {
          'settlement': {
            'id': '9001',
            'settleMonth': '2026-11',
            'orderCount': 2,
            'totalAmount': 195.0,
            'commissionAmount': 56.5,
            'disputeCount': 0,
            'status': 'DRAFT',
            'generatedAt': '2026-11-26T09:00:00',
            'updatedAt': '2026-11-26T09:00:00',
          },
          'items': [
            {
              'id': '9101',
              'settlementId': '9001',
              'orderNo': 'WO20261115001',
              'projectType': '净水器安装',
              'finishedAt': '2026-11-15T16:20:00',
              'ruleName': '净水器安装 30%',
              'baseAmount': 95.0,
              'rate': 0.3,
              'commissionAmount': 28.5,
              'disputeFlag': 0,
              'disputeStatus': 'NONE',
              'originalAmount': null,
              'adjustedAmount': null,
            },
            {
              'id': '9102',
              'settlementId': '9001',
              'orderNo': 'WO20261120001',
              'projectType': '净水器维修',
              'finishedAt': '2026-11-20T11:05:00',
              'ruleName': '净水器维修 28%',
              'baseAmount': 100.0,
              'rate': 0.28,
              'commissionAmount': 28.0,
              'disputeFlag': 0,
              'disputeStatus': 'NONE',
              'originalAmount': null,
              'adjustedAmount': null,
            },
          ],
        },
        '9002': {
          'settlement': {
            'id': '9002',
            'settleMonth': '2026-10',
            'orderCount': 1,
            'totalAmount': 100.0,
            'commissionAmount': 20.0,
            'disputeCount': 0,
            'status': 'CONFIRMED',
            'generatedAt': '2026-11-02T09:00:00',
            'updatedAt': '2026-11-05T18:30:00',
          },
          'items': [
            {
              'id': '9201',
              'settlementId': '9002',
              'orderNo': 'WO20261028003',
              'projectType': '热水器安装',
              'finishedAt': '2026-10-28T15:10:00',
              'ruleName': '默认按单 20%',
              'baseAmount': 100.0,
              'rate': 0.2,
              'commissionAmount': 20.0,
              'disputeFlag': 0,
              'disputeStatus': 'NONE',
              'originalAmount': null,
              'adjustedAmount': null,
            },
          ],
        },
      };

  /// 留证假数据：photos / signature / charge，按工单分开存，
  /// 上传成功后详情页能立刻看到"已签署""已收款"，而不是写死返回值。
  static final Map<String, Map<String, dynamic>> evidenceStore = {};

  static Map<String, dynamic> _evidenceOf(String id) => evidenceStore.putIfAbsent(
        id,
        () => <String, dynamic>{
          'photos': <Map<String, dynamic>>[],
          'signature': null,
          'charge': null,
        },
      );

  static List<Map<String, dynamic>> _photosOf(String id) =>
      (_evidenceOf(id)['photos'] as List).cast<Map<String, dynamic>>();

  static final Map<String, List<Map<String, dynamic>>> timelineStore = {
    '5002': [
      {
        'fromStatus': 'WAIT_DISPATCH',
        'toStatus': '已派',
        'operatorName': '张客服',
        'client': 'ADMIN',
        'remark': '按区域与技能派给刘海涛',
        'createdAt': '2026-11-25T09:02:00',
      },
    ],
    '5001': [
      {
        'fromStatus': 'WAIT_DISPATCH',
        'toStatus': '已派',
        'operatorName': '张客服',
        'client': 'ADMIN',
        'remark': '派单',
        'createdAt': '2026-11-25T08:40:00',
      },
      {
        'fromStatus': 'DISPATCHED',
        'toStatus': '已接单',
        'operatorName': '刘海涛',
        'client': 'APP',
        'remark': '师傅接单',
        'createdAt': '2026-11-25T08:52:00',
      },
    ],
  };

  /// 最近一次打卡上报，测试里可以断言手动录入的标记
  static Map<String, dynamic>? lastCheckin;

  static Map<String, dynamic> _order(
    String id,
    String no,
    String customer,
    String phone,
    String status,
    String label, {
    String address = '洪山区珞喻路 100 号',
    String productType = '净水器',
    String remark = '',
  }) =>
      {
        'id': id,
        'orderNo': no,
        'customerName': customer,
        'customerPhone': phone,
        'city': '武汉',
        'district': '洪山区',
        'address': address,
        'lng': 114.402315,
        'lat': 30.511286,
        'productType': productType,
        'serviceType': '安装',
        'requireTime': '2026-11-25T14:00:00',
        'remark': remark,
        'status': status,
        'statusLabel': label,
        'allowedNext': const <String>[],
        'technicianName': '刘海涛',
        'dispatchCount': 1,
        'doorFee': 50.0,
        'materialFee': 30.0,
        'totalFee': 80.0,
        'checkinAbnormal': 0,
        'evidenceOk': 0,
        'createdAt': '2026-11-25T08:30:00',
        'dispatchedAt': '2026-11-25T09:02:00',
        'acceptedAt': status == 'ACCEPTED' ? '2026-11-25T09:10:00' : '',
        'departedAt': '',
        'arrivedAt': '',
        'finishedAt': status == 'COMPLETED' ? '2026-11-24T17:20:00' : '',
      };

  static void _setStatus(String id, String status, String label) {
    final o = orderStore[id];
    if (o == null) {
      return;
    }
    o['status'] = status;
    o['statusLabel'] = label;
    if (status == 'ACCEPTED') {
      o['acceptedAt'] = '2026-11-25T09:30:00';
    }
    if (status == 'ON_THE_WAY') {
      o['departedAt'] = '2026-11-25T09:40:00';
    }
    if (status == 'IN_SERVICE') {
      o['arrivedAt'] = '2026-11-25T10:05:00';
    }
  }

  static Map<String, dynamic> handle(String method, Uri uri, String body) {
    final path = uri.path;
    if (path == '/api/auth/app/login') {
      return _ok({
        'token': 'fake-token',
        'username': 'T002',
        'realName': '刘海涛',
        'userType': 'TECH',
        'technician': {
          'id': '3002',
          'techNo': 'T002',
          'city': '武汉',
          'district': '洪山区',
          'score': '4.70',
          'currentOrders': 1,
        },
      });
    }
    if (path == '/api/auth/logout') {
      return _ok(null);
    }
    if (path == '/api/auth/password' && method == 'POST') {
      final req = jsonDecode(body) as Map<String, dynamic>;
      // 演示账号 T002 的密码是 Tech@123，原密码不对时复刻后端的 2003
      if (req['oldPassword'] != 'Tech@123') {
        return {'code': 2003, 'message': '原密码不正确', 'data': null};
      }
      return _ok(null);
    }
    if (path == '/api/app/parts') {
      return _ok(parts);
    }
    if (path == '/api/app/part-docs/mine') {
      return _ok(docs);
    }
    if (path == '/api/app/settlements') {
      return _ok(settlementStore.values.toList());
    }
    final dm = RegExp(r'^/api/app/settlement-items/([A-Za-z0-9]+)/dispute$').firstMatch(path);
    if (dm != null && method == 'POST') {
      final itemId = dm.group(1);
      final req = jsonDecode(body) as Map<String, dynamic>;
      for (final s in settlementStore.values) {
        final items = (s['items'] as List).cast<Map<String, dynamic>>();
        final matched = items.where((i) => i['id'] == itemId).toList();
        if (matched.isEmpty) {
          continue;
        }
        matched.first
          ..['disputeFlag'] = 1
          ..['disputeStatus'] = 'PENDING'
          ..['disputeReason'] = req['reason'];
        final meta = s['settlement'] as Map<String, dynamic>;
        meta['disputeCount'] = (meta['disputeCount'] as int) + 1;
        return _ok(matched.first);
      }
      return {'code': 2404, 'message': '结算明细不存在', 'data': null};
    }
    if (path == '/api/app/orders/mine') {
      final status = uri.queryParameters['status'] ?? '';
      // 不带 status 时按后端口径返回"非待派、非取消"的全部工单（核销选单用）
      final wanted = status.isEmpty
          ? const ['DISPATCHED', 'ACCEPTED', 'ON_THE_WAY', 'IN_SERVICE', 'COMPLETED', 'REVISITED']
          : status.split(',');
      return _ok(orderStore.values.where((o) => wanted.contains(o['status'])).toList());
    }
    if (path == '/api/app/home/summary') {
      int c(String s) => orderStore.values.where((o) => o['status'] == s).length;
      return _ok({
        'pendingCount': c('DISPATCHED'),
        'acceptedCount': c('ACCEPTED'),
        'onTheWayCount': c('ON_THE_WAY'),
        'inServiceCount': c('IN_SERVICE'),
        'completedCount': c('COMPLETED'),
      });
    }
    if (path == '/api/files/upload' && method == 'POST') {
      return _ok({
        'url': '/files/2026/11/26/fake.png',
        'size': 1024,
        'contentType': 'image/png',
      });
    }
    final pm = RegExp(r'^/api/app/photos/([A-Za-z0-9]+)$').firstMatch(path);
    if (pm != null && method == 'DELETE') {
      final photoId = pm.group(1);
      for (final entry in evidenceStore.values) {
        (entry['photos'] as List).removeWhere((p) => (p as Map)['id'] == photoId);
      }
      return _ok(null);
    }
    final om = RegExp(r'^/api/app/orders/([A-Za-z0-9]+)(?:/([a-z]+))?$').firstMatch(path);
    if (om != null) {
      final id = om.group(1)!;
      final sub = om.group(2);
      if (sub == null) {
        final order = orderStore[id];
        return order == null
            ? {'code': 2404, 'message': '工单不存在', 'data': null}
            : _ok(order);
      }
      if (sub == 'timeline') {
        return _ok(timelineStore[id] ?? const <Map<String, dynamic>>[]);
      }
      if (sub == 'evidence') {
        return _ok(_evidence(id));
      }
      if (sub == 'photos') {
        if (method == 'POST') {
          final req = jsonDecode(body) as Map<String, dynamic>;
          final photo = <String, dynamic>{
            'id': '77${_photosOf(id).length + 1}',
            'orderId': id,
            'photoType': req['photoType'],
            'url': req['url'],
            'watermarkText': req['watermarkText'],
            'shotAt': req['shotAt'] ?? '2026-11-25T14:20:00',
            'shotLng': req['shotLng'],
            'shotLat': req['shotLat'],
            'createdAt': '2026-11-25T14:20:00',
          };
          _photosOf(id).add(photo);
          return _ok(photo);
        }
        return _ok(_photosOf(id));
      }
      if (sub == 'signature') {
        if (method == 'POST') {
          final req = jsonDecode(body) as Map<String, dynamic>;
          final sig = <String, dynamic>{
            'customerName': req['customerName'],
            'imageUrl': req['imageUrl'],
            'signedAt': '2026-11-25T14:30:00',
            'signIp': '127.0.0.1',
          };
          _evidenceOf(id)['signature'] = sig;
          return _ok(sig);
        }
        return _ok(_evidenceOf(id)['signature']);
      }
      if (sub == 'charges') {
        if (method == 'POST') {
          final req = jsonDecode(body) as Map<String, dynamic>;
          final door = (req['doorFee'] as num).toDouble();
          final material = (req['materialFee'] as num).toDouble();
          final cash = req['payMethod'] == 'CASH';
          final charge = <String, dynamic>{
            'orderId': id,
            'doorFee': door,
            'materialFee': material,
            'totalFee': door + material,
            'payMethod': req['payMethod'],
            'payStatus': 'PAID',
            'payChannel': cash ? 'CASH' : 'MOCK',
            'cashReceiver': req['cashReceiver'],
            'paidAt': '2026-11-25T14:40:00',
            'remark': req['remark'],
          };
          _evidenceOf(id)['charge'] = charge;
          // 收费会同步回工单金额，列表与详情都看 work_order
          orderStore[id]?['doorFee'] = door;
          orderStore[id]?['materialFee'] = material;
          orderStore[id]?['totalFee'] = door + material;
          return _ok(charge);
        }
        return _ok(_evidenceOf(id)['charge']);
      }
      if (method == 'POST') {
        switch (sub) {
          case 'accept':
            _setStatus(id, 'ACCEPTED', '已接单');
            return _ok(null);
          case 'depart':
            _setStatus(id, 'ON_THE_WAY', '已出发');
            return _ok(null);
          case 'start':
            _setStatus(id, 'IN_SERVICE', '服务中');
            return _ok(null);
          case 'complete':
            _setStatus(id, 'COMPLETED', '已完成');
            return _ok(null);
          case 'reject':
            orderStore[id]?['status'] = 'WAIT_DISPATCH';
            return _ok(null);
          case 'checkin':
            return _ok(_checkin(id, jsonDecode(body) as Map<String, dynamic>));
        }
      }
    }
    if (path == '/api/app/part-docs' && method == 'POST') {
      final req = jsonDecode(body) as Map<String, dynamic>;
      return _ok({
        'id': '9001',
        'docNo': 'LY-20261125-009',
        'docType': req['docType'],
        'docTypeLabel': '领用单',
        'status': 'PENDING',
        'statusLabel': '待审核',
        'totalAmount': 12.0,
        'items': [
          {
            'partId': '4004',
            'partName': '密封圈套装',
            'unit': '套',
            'qty': 1,
            'price': 12.0,
            'amount': 12.0,
            'stock': 200,
          }
        ],
      });
    }
    return {'code': 404, 'message': 'fake 未实现：$path', 'data': null};
  }

  static final Map<String, Map<String, dynamic>> checkinStore = {};

  static const double _orderLng = 114.402315;
  static const double _orderLat = 30.511286;

  /// 复刻服务端那三条判定：偏差 > 500m、精度 > ±100m、模拟定位
  static Map<String, dynamic> _checkin(String id, Map<String, dynamic> body) {
    lastCheckin = body;
    final lng = (body['lng'] as num).toDouble();
    final lat = (body['lat'] as num).toDouble();
    final acc = (body['accuracyM'] as num?)?.toDouble() ?? 50;
    final mock = body['mockLocation'] == true;
    final dx = (lng - _orderLng).abs() * 96000;
    final dy = (lat - _orderLat).abs() * 111000;
    final deviation = dx > dy ? dx : dy;

    String? reason;
    if (mock) {
      reason = '设备处于模拟定位环境';
    } else if (deviation > 500) {
      reason = '偏差 ${deviation.toStringAsFixed(0)} 米，超出 500 米范围';
    } else if (acc > 100) {
      reason = '定位精度 ±${acc.toStringAsFixed(0)} 米，低于 100 米要求';
    }
    final abnormal = reason != null;
    final vo = <String, dynamic>{
      'id': '88$id',
      'orderId': id,
      'checkinAt': '2026-11-25T14:12:00',
      'lng': lng,
      'lat': lat,
      'accuracyM': acc,
      'deviationM': double.parse(deviation.toStringAsFixed(1)),
      'addressText': orderStore[id]?['address'] ?? '',
      'status': abnormal ? 'ABNORMAL' : 'NORMAL',
      'statusLabel': abnormal ? '异常' : '正常',
      'abnormalReason': reason ?? '',
      'auditStatus': abnormal ? 'PENDING' : 'NONE',
      'auditStatusLabel': abnormal ? '待审核' : '无需审核',
      'auditRemark': '',
      'blocking': abnormal,
      'tip': abnormal ? '已转客服审核，通过后才能开始服务' : '打卡正常，可以开始服务',
      'mockLocation': mock ? 1 : 0,
    };
    checkinStore[id] = vo;
    return vo;
  }

  static Map<String, dynamic> _evidence(String id) {
    final photos = _photosOf(id);
    final signature = _evidenceOf(id)['signature'];
    final charge = _evidenceOf(id)['charge'] as Map<String, dynamic>?;
    List<Map<String, dynamic>> of(String type) =>
        photos.where((p) => p['photoType'] == type).toList();
    final before = of('BEFORE');
    final after = of('AFTER');
    final missing = <String>[
      if (before.isEmpty) '安装前照片至少 1 张',
      if (after.isEmpty) '安装后照片至少 1 张',
      if (signature == null) '客户签名缺失',
      if (charge == null) '未登记收款' else if (charge['payStatus'] != 'PAID') '收费尚未完成支付',
    ];
    return {
      'orderId': id,
      'orderNo': orderStore[id]?['orderNo'],
      'beforePhotos': before,
      'afterPhotos': after,
      'sitePhotos': of('SITE'),
      'signature': signature,
      'charge': charge,
      'checkin': checkinStore[id],
      'completable': missing.isEmpty,
      'missing': missing,
      'photoCount': photos.length,
    };
  }

  static const List<Map<String, dynamic>> parts = [
    {
      'id': '4001',
      'partCode': 'PJ-0001',
      'partName': '净水器安装支架',
      'category': '支架',
      'unit': '套',
      'price': 45.0,
      'stock': 50,
      'safetyStock': 10,
      'lowStock': false,
      'onHand': 0,
    },
    {
      'id': '4002',
      'partCode': 'PJ-0002',
      'partName': '空调挂机支架 1.5P',
      'category': '支架',
      'unit': '套',
      'price': 65.0,
      'stock': 2,
      'safetyStock': 5,
      'lowStock': true,
      'onHand': 1,
    },
    {
      'id': '4004',
      'partCode': 'PJ-0004',
      'partName': '密封圈套装',
      'category': '辅材',
      'unit': '套',
      'price': 12.0,
      'stock': 200,
      'safetyStock': 30,
      'lowStock': false,
      'onHand': 6,
    },
    {
      'id': '4015',
      'partCode': 'PJ-0015',
      'partName': '生料带',
      'category': '辅材',
      'unit': '卷',
      'price': 5.0,
      'stock': 300,
      'safetyStock': 50,
      'lowStock': false,
      'onHand': 5,
    },
  ];

  static const List<Map<String, dynamic>> docs = [
    {
      'id': '4401',
      'docNo': 'LY-20261125-002',
      'docType': 'PICK',
      'docTypeLabel': '领用单',
      'status': 'APPROVED',
      'statusLabel': '已通过',
      'totalAmount': 15.0,
      'remark': '早上出发前领料',
      'auditByName': '张客服',
      'createdAt': '2026-11-25T09:12:00',
      'items': [
        {
          'partId': '4015',
          'partName': '生料带',
          'unit': '卷',
          'qty': 3,
          'price': 5.0,
          'amount': 15.0,
          'stock': 300,
        }
      ],
    },
    {
      'id': '4402',
      'docNo': 'HX-20261125-001',
      'docType': 'WRITE_OFF',
      'docTypeLabel': '核销单',
      'status': 'PENDING',
      'statusLabel': '待审核',
      'totalAmount': 6.0,
      'orderNo': 'WO20261124001',
      'customerName': '王芳',
      'createdAt': '2026-11-25T15:40:00',
      'items': [
        {
          'partId': '4004',
          'partName': '密封圈套装',
          'unit': '套',
          'qty': 1,
          'price': 6.0,
          'amount': 6.0,
          'stock': 200,
        }
      ],
    },
    {
      'id': '4403',
      'docNo': 'TK-20261124-003',
      'docType': 'RETURN',
      'docTypeLabel': '退库单',
      'status': 'REJECTED',
      'statusLabel': '已驳回',
      'totalAmount': 10.0,
      'auditRemark': '该批料已拆封，不能回库',
      'createdAt': '2026-11-24T18:05:00',
      'items': [
        {
          'partId': '4015',
          'partName': '生料带',
          'unit': '卷',
          'qty': 2,
          'price': 5.0,
          'amount': 10.0,
          'stock': 300,
        }
      ],
    },
  ];
}

/// 加载系统中文字体与 Flutter 自带的图标字体，让测试渲染出来的文字、图标可读。
/// 缺字体时静默跳过——这只是为了截图好看，不影响断言。
Future<void> loadChineseFont() async {
  Future<void> load(String family, List<String> paths) async {
    for (final path in paths) {
      final file = File(path);
      if (!file.existsSync()) {
        continue;
      }
      try {
        final data = ByteData.sublistView(Uint8List.fromList(file.readAsBytesSync()));
        await (FontLoader(family)..addFont(Future.value(data))).load();
        return;
      } catch (_) {
        // 换下一个字体继续试
      }
    }
  }

  const cn = [r'C://Windows//Fonts//simhei.ttf', r'C://Windows//Fonts//msyh.ttc'];
  await load('Roboto', cn);
  // 工单号、经纬度用了 monospace，等宽字体缺中文时同样会变方块
  await load('monospace', cn);
  await load('MaterialIcons', const [
    r'F://dev//flutter//bin//cache//artifacts//material_fonts//MaterialIcons-Regular.otf',
    r'F://dev//flutter//bin//cache//artifacts//material_fonts//materialicons-regular.otf',
  ]);
}
