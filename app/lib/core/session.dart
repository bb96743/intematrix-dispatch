import 'package:flutter/foundation.dart';

import 'api.dart';

/// 登录态。师傅端的 technicianId 完全由后端从 token 里取，
/// 客户端不参与，也就不存在替别人建单的口子。
class Session {
  Session._();

  static final ValueNotifier<bool> loggedIn = ValueNotifier<bool>(false);

  static String realName = '';
  static String username = '';
  static String techNo = '';
  static String city = '';
  static String district = '';
  static String score = '';
  static int currentOrders = 0;
  static Map<String, dynamic> technician = <String, dynamic>{};

  static Future<void> login({
    required String baseUrl,
    required String username,
    required String password,
  }) async {
    Api.baseUrl = _normalize(baseUrl);
    final data = await Api.post('/api/auth/app/login', body: {
      'username': username,
      'password': password,
    });
    final map = data as Map<String, dynamic>;
    Api.token = map['token'] as String?;
    if (Api.token == null) {
      throw ApiException('登录失败：未拿到 token');
    }
    Session.username = asText(map['username']);
    realName = asText(map['realName']);
    final tech = map['technician'];
    technician = tech is Map<String, dynamic> ? tech : <String, dynamic>{};
    techNo = asText(technician['techNo']);
    city = asText(technician['city']);
    district = asText(technician['district']);
    score = asText(technician['score']);
    currentOrders = asInt(technician['currentOrders']);
    loggedIn.value = true;
  }

  static Future<void> logout() async {
    try {
      await Api.post('/api/auth/logout');
    } catch (_) {
      // 退出接口失败不影响本地清理
    }
    Api.token = null;
    technician = <String, dynamic>{};
    realName = '';
    username = '';
    techNo = '';
    city = '';
    district = '';
    score = '';
    currentOrders = 0;
    loggedIn.value = false;
  }

  static String _normalize(String url) {
    var u = url.trim();
    if (u.isEmpty) {
      return Api.defaultBaseUrl;
    }
    if (!u.startsWith('http://') && !u.startsWith('https://')) {
      u = 'http://$u';
    }
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }
}
