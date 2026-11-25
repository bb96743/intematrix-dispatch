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
    if (path == '/api/app/parts') {
      return _ok(parts);
    }
    if (path == '/api/app/part-docs/mine') {
      return _ok(docs);
    }
    if (path == '/api/app/orders/mine') {
      return _ok([
        {
          'id': '5001',
          'orderNo': 'WO20261125001',
          'customerName': '李文静',
          'status': 'ACCEPTED',
          'statusLabel': '已接单',
          'address': '洪山区珞喻路 100 号',
        },
      ]);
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

/// 加载系统中文字体，让测试渲染出来的文字可读（缺字体时静默跳过）
Future<void> loadChineseFont() async {
  for (final path in [r'C:\Windows\Fonts\simhei.ttf', r'C:\Windows\Fonts\msyh.ttc']) {
    final file = File(path);
    if (!file.existsSync()) {
      continue;
    }
    try {
      final data = ByteData.sublistView(Uint8List.fromList(file.readAsBytesSync()));
      final loader = FontLoader('Roboto')..addFont(Future.value(data));
      await loader.load();
      return;
    } catch (_) {
      // 换下一个字体继续试
    }
  }
}
