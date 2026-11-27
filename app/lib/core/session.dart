import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'api.dart';
import 'store.dart';

/// 登录态。师傅端的 technicianId 完全由后端从 token 里取，
/// 客户端不参与，也就不存在替别人建单的口子。
///
/// token 与服务地址落在原生 SharedPreferences 里，杀进程重开不用重新登录；
/// 密码从来不保存，退出登录会把本地痕迹一并清掉。
class Session {
  Session._();

  static const String _kBaseUrl = 'baseUrl';
  static const String _kToken = 'token';
  static const String _kUsername = 'username';
  static const String _kRealName = 'realName';
  static const String _kTechnician = 'technician';

  static final ValueNotifier<bool> loggedIn = ValueNotifier<bool>(false);

  static String realName = '';
  static String username = '';
  static String techNo = '';
  static String city = '';
  static String district = '';
  static String score = '';
  static int currentOrders = 0;
  static Map<String, dynamic> technician = <String, dynamic>{};

  /// 冷启动恢复登录态。返回 true 表示已登录（可能用的是缓存档案）。
  ///
  /// 顺序是「先点亮界面，再后台校验」：断网时仍能进首页看缓存，
  /// 只有后端明确返回 401（token 过期 / 账号被停用）才清本地登录态。
  static Future<bool> restore() async {
    final savedBaseUrl = await Store.read(_kBaseUrl);
    if (savedBaseUrl != null && savedBaseUrl.isNotEmpty) {
      Api.baseUrl = _normalize(savedBaseUrl);
    }
    final token = await Store.read(_kToken);
    if (token == null || token.isEmpty) {
      return false;
    }
    Api.token = token;
    _applyCached(
      username: await Store.read(_kUsername),
      realName: await Store.read(_kRealName),
      profileJson: await Store.read(_kTechnician),
    );
    loggedIn.value = true;
    await _refreshProfile();
    return true;
  }

  /// 用本地 token 换一次最新档案；失败时保留缓存，不让用户掉线。
  static Future<void> _refreshProfile() async {
    try {
      final data = await Api.get('/api/app/profile');
      if (data is Map<String, dynamic>) {
        applyProfile(data);
        await _persist();
      }
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await logout();
      }
    }
  }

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
    applyProfile(map);
    loggedIn.value = true;
    await _persist();
  }

  /// 登录响应与 /api/app/profile 的结构一致，统一走这里解析
  static void applyProfile(Map<String, dynamic> map) {
    username = asText(map['username']);
    realName = asText(map['realName']);
    final tech = map['technician'];
    technician = tech is Map<String, dynamic> ? tech : <String, dynamic>{};
    techNo = asText(technician['techNo']);
    city = asText(technician['city']);
    district = asText(technician['district']);
    score = asText(technician['score']);
    currentOrders = asInt(technician['currentOrders']);
  }

  /// 退出登录：先尽力通知服务端拉黑 token，再无条件清本地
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
    // 先切界面再清本地：原生存储即便异常/超时，也不该把用户卡在已登录页面
    loggedIn.value = false;
    // 保留服务地址：同一台设备下次登录不用重新输 IP
    await Store.remove(_kToken);
    await Store.remove(_kUsername);
    await Store.remove(_kRealName);
    await Store.remove(_kTechnician);
  }

  static Future<void> _persist() async {
    await Store.write(_kBaseUrl, Api.baseUrl);
    await Store.write(_kToken, Api.token);
    await Store.write(_kUsername, username);
    await Store.write(_kRealName, realName);
    await Store.write(
      _kTechnician,
      jsonEncode({
        'techNo': techNo,
        'city': city,
        'district': district,
        'score': score,
        'currentOrders': currentOrders,
      }),
    );
  }

  static void _applyCached({
    String? username,
    String? realName,
    String? profileJson,
  }) {
    Session.username = username ?? '';
    Session.realName = realName ?? '';
    if (profileJson == null || profileJson.isEmpty) {
      return;
    }
    try {
      final decoded = jsonDecode(profileJson);
      if (decoded is Map<String, dynamic>) {
        technician = decoded;
        techNo = asText(decoded['techNo']);
        city = asText(decoded['city']);
        district = asText(decoded['district']);
        score = asText(decoded['score']);
        currentOrders = asInt(decoded['currentOrders']);
      }
    } catch (_) {
      // 缓存损坏就当没有，随后 /api/app/profile 会补回来
    }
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
