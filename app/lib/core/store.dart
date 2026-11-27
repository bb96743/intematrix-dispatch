import 'package:flutter/services.dart';

/// 轻量键值存储：直接落到原生 SharedPreferences，不引第三方插件。
///
/// 只存三样东西：服务地址、登录 token、登录时拿到的师傅档案。
/// 没有敏感数据落盘（密码从不保存），清缓存或退出登录即清空。
class Store {
  Store._();

  static const MethodChannel _channel = MethodChannel('tech.intematrix.dispatch/store');

  static Future<String?> read(String key) async {
    try {
      return await _channel.invokeMethod<String>('get', {'key': key});
    } on MissingPluginException {
      // 单元测试 / 桌面调试环境没有原生实现，按未存过处理
      return null;
    } on PlatformException {
      return null;
    }
  }

  static Future<void> write(String key, String? value) async {
    try {
      if (value == null) {
        await _channel.invokeMethod<bool>('remove', {'key': key});
      } else {
        await _channel.invokeMethod<bool>('put', {'key': key, 'value': value});
      }
    } on MissingPluginException {
      // 忽略：没有原生实现时退化为不持久化
    } on PlatformException {
      // 存储失败不影响当前会话，下次打开重新登录即可
    }
  }

  static Future<void> remove(String key) async {
    try {
      await _channel.invokeMethod<bool>('remove', {'key': key});
    } on MissingPluginException {
      // 忽略
    } on PlatformException {
      // 忽略
    }
  }

  static Future<void> clear() async {
    try {
      await _channel.invokeMethod<bool>('clear');
    } on MissingPluginException {
      // ignore
    } on PlatformException {
      // ignore
    }
  }
}
