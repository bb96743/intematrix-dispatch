import 'package:flutter/services.dart';

/// 地图 / 拨号 / 版本号这类系统能力失败时抛出的统一异常。
class SystemFailure implements Exception {
  SystemFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 系统能力桥：调起地图导航、拨号盘，读取 APK 版本号。
///
/// 地图不内嵌 SDK（各家都要申请 Key 并绑定包名签名，换签名就失效），
/// 用 geo: 协议交给系统地图选择器；拨号走 ACTION_DIAL，不申请 CALL_PHONE。
class SystemBridge {
  SystemBridge._();

  static const MethodChannel _channel = MethodChannel('tech.intematrix.dispatch/system');

  /// 打开地图导航。坐标为空时抛 [SystemFailure]，由页面提示复制地址。
  static Future<void> openMap({
    required double lat,
    required double lng,
    String label = '',
  }) async {
    await _invoke('openMap', {'lat': lat, 'lng': lng, 'label': label});
  }

  static Future<void> dial(String phone) async {
    await _invoke('dial', {'phone': phone});
  }

  /// 返回 `1.0.0 (1)`；取不到时返回 `—`
  static Future<String> appVersion() async {
    try {
      final data = await _channel.invokeMapMethod<String, dynamic>('appVersion');
      final name = '${data?['versionName'] ?? ''}';
      final code = '${data?['versionCode'] ?? ''}';
      if (name.isEmpty) {
        return '—';
      }
      return code.isEmpty ? name : '$name ($code)';
    } on MissingPluginException {
      return '—';
    } on PlatformException {
      return '—';
    }
  }

  static Future<void> _invoke(String method, Map<String, dynamic> args) async {
    try {
      final ok = await _channel.invokeMethod<bool>(method, args);
      // 原生侧成功会回 true；回 null 说明没有对应实现（测试环境 / 桌面端）
      if (ok != true) {
        throw SystemFailure('当前运行环境不支持该操作，请在真机上使用');
      }
    } on MissingPluginException {
      throw SystemFailure('当前运行环境不支持该操作，请在真机上使用');
    } on PlatformException catch (e) {
      throw SystemFailure(e.message ?? '操作失败');
    }
  }
}
