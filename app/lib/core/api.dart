import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// 后端统一返回 `{code, message, data}`，code == 0 为成功。
class ApiException implements Exception {
  ApiException(this.message, {this.code});

  final String message;
  final int? code;

  /// 登录态失效，需要重新登录
  bool get isUnauthorized => code == 401;

  @override
  String toString() => message;
}

class Api {
  Api._();

  /// Android 模拟器访问宿主机固定是 10.0.2.2；真机填电脑的局域网 IP，
  /// 登录页可以直接改并即时生效。
  ///
  /// 默认不打端口：docker 部署只有 nginx 的 80 端口对外，后端 8080 并不发布；
  /// 直跑 jar（开发模式）时在地址里补 `:8080` 即可。
  /// 打包时可用 `--dart-define=API_BASE=http://192.168.1.8` 预置现场地址。
  static const String defaultBaseUrl =
      String.fromEnvironment('API_BASE', defaultValue: 'http://10.0.2.2');

  static String baseUrl = defaultBaseUrl;
  static String? token;

  static Map<String, String> get _headers => {
        'Content-Type': 'application/json; charset=utf-8',
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  static Uri _uri(String path, Map<String, dynamic>? query) {
    final uri = Uri.parse('$baseUrl$path');
    if (query == null || query.isEmpty) {
      return uri;
    }
    final qp = <String, String>{};
    query.forEach((k, v) {
      if (v != null && '$v'.isNotEmpty) {
        qp[k] = '$v';
      }
    });
    return uri.replace(queryParameters: {...uri.queryParameters, ...qp});
  }

  static Future<dynamic> get(String path, {Map<String, dynamic>? query}) {
    return _send('GET', path, query: query);
  }

  static Future<dynamic> post(String path, {Map<String, dynamic>? body}) {
    return _send('POST', path, body: body);
  }

  static Future<dynamic> delete(String path) => _send('DELETE', path);

  static Future<dynamic> _send(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? body,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.openUrl(method, _uri(path, query));
      _headers.forEach((k, v) => req.headers.set(k, v));
      req.headers.contentType = ContentType('application', 'json', charset: 'utf-8');
      if (body != null) {
        req.add(utf8.encode(jsonEncode(body)));
      }
      final res = await req.close().timeout(const Duration(seconds: 20));
      final text = await res.transform(utf8.decoder).join();
      return _unwrap(text, res.statusCode);
    } on SocketException {
      throw ApiException('连不上服务器（$baseUrl），请检查网络，或在登录页修改服务地址');
    } on HandshakeException {
      throw ApiException('HTTPS 握手失败，请确认服务地址是否正确');
    } on TimeoutException {
      throw ApiException('请求超时，请稍后重试');
    } finally {
      client.close(force: true);
    }
  }

  /// 上传图片等二进制文件。手写 multipart，不引 dio/http，
  /// 上传失败的错误提示与普通请求保持一致。
  static Future<Map<String, dynamic>> upload(
    String path,
    Uint8List bytes, {
    String filename = 'photo.png',
    String contentType = 'image/png',
    String field = 'file',
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    final boundary = '----dispatch${DateTime.now().microsecondsSinceEpoch}';
    try {
      final req = await client.postUrl(_uri(path, null));
      req.headers.set('Accept', 'application/json');
      if (token != null) {
        req.headers.set('Authorization', 'Bearer $token');
      }
      req.headers.contentType =
          ContentType('multipart', 'form-data', parameters: {'boundary': boundary});
      req.add(utf8.encode('--$boundary\r\n'
          'Content-Disposition: form-data; name="$field"; filename="$filename"\r\n'
          'Content-Type: $contentType\r\n\r\n'));
      req.add(bytes);
      req.add(utf8.encode('\r\n--$boundary--\r\n'));
      final res = await req.close().timeout(const Duration(seconds: 60));
      final text = await res.transform(utf8.decoder).join();
      final data = _unwrap(text, res.statusCode);
      if (data is Map<String, dynamic>) {
        return data;
      }
      throw ApiException('上传响应格式异常', code: res.statusCode);
    } on SocketException {
      throw ApiException('图片上传失败：连不上服务器（$baseUrl）');
    } on TimeoutException {
      throw ApiException('图片上传超时，请检查网络后重试');
    } finally {
      client.close(force: true);
    }
  }

  /// 后端返回的是 `/files/xxx` 相对地址，展示前补上服务地址
  static String fileUrl(String url) {
    if (url.isEmpty || url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }
    return '$baseUrl${url.startsWith('/') ? '' : '/'}$url';
  }

  static dynamic _unwrap(String text, int status) {
    if (text.isEmpty) {
      if (status >= 200 && status < 300) {
        return null;
      }
      throw ApiException('服务返回 HTTP $status', code: status);
    }
    Map<String, dynamic>? json;
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map<String, dynamic>) {
        json = decoded;
      }
    } catch (_) {
      json = null;
    }
    if (json == null) {
      throw ApiException('响应格式异常（HTTP $status）', code: status);
    }
    final code = json['code'] is int ? json['code'] as int : -1;
    if (code == 0) {
      return json['data'];
    }
    if (code == 401 || status == 401) {
      throw ApiException('登录已过期，请重新登录', code: 401);
    }
    throw ApiException((json['message'] as String?) ?? '请求失败（$code）', code: code);
  }

  /// 数字字段可能被序列化成字符串（雪花 id），统一取字符串
  static String asId(dynamic v) => v == null ? '' : '$v';
}

double asDouble(dynamic v) {
  if (v == null) {
    return 0;
  }
  if (v is num) {
    return v.toDouble();
  }
  return double.tryParse('$v') ?? 0;
}

int asInt(dynamic v) {
  if (v == null) {
    return 0;
  }
  if (v is num) {
    return v.toInt();
  }
  return int.tryParse('$v') ?? 0;
}

String asText(dynamic v) => v == null ? '' : '$v';
