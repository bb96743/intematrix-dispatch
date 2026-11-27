import 'dart:async';

import 'package:flutter/services.dart';

/// 一次定位结果。字段和后端 CheckinRequest 对齐，直接塞进打卡请求。
class DeviceFix {
  DeviceFix({
    required this.lng,
    required this.lat,
    required this.accuracy,
    required this.provider,
    required this.mock,
    this.manual = false,
  });

  final double lng;
  final double lat;
  final double accuracy;
  final String provider;

  /// 设备处于模拟定位环境，服务端会直接把打卡判为异常
  final bool mock;

  /// 手动录入（权限被拒 / 定位超时时的兜底），UI 上要标出来
  final bool manual;

  String get coordinate => '${lng.toStringAsFixed(6)}, ${lat.toStringAsFixed(6)}';

  DeviceFix copyWith({double? lng, double? lat, double? accuracy, bool? mock, bool? manual}) => DeviceFix(
        lng: lng ?? this.lng,
        lat: lat ?? this.lat,
        accuracy: accuracy ?? this.accuracy,
        provider: provider,
        mock: mock ?? this.mock,
        manual: manual ?? this.manual,
      );
}

class LocationFailure implements Exception {
  LocationFailure(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

/// 定位桥：Android 侧用系统 LocationManager 取一次实时定位。
/// 不引第三方插件，避免政企机型缺 Google Play 服务。
class LocationService {
  LocationService._();

  static const MethodChannel _channel = MethodChannel('tech.intematrix.dispatch/location');

  static Future<DeviceFix> currentFix() async {
    try {
      // 原生侧 15 秒超时，这里再兜一层：通道本身卡住时不能让界面一直转圈
      final map = await _channel
          .invokeMapMethod<String, dynamic>('currentFix')
          .timeout(const Duration(seconds: 20));
      if (map == null) {
        throw LocationFailure('定位失败：设备没有返回坐标');
      }
      return DeviceFix(
        lng: _d(map['lng']),
        lat: _d(map['lat']),
        accuracy: _d(map['accuracy']),
        provider: '${map['provider'] ?? ''}',
        mock: map['mock'] == true,
      );
    } on MissingPluginException {
      throw LocationFailure('当前运行环境没有定位能力，请手动录入坐标', code: 'no_plugin');
    } on PlatformException catch (e) {
      throw LocationFailure(e.message ?? '定位失败', code: e.code);
    } on TimeoutException {
      throw LocationFailure('定位超时，请手动录入坐标', code: 'timeout');
    }
  }

  static double _d(dynamic v) {
    if (v is num) {
      return v.toDouble();
    }
    return double.tryParse('$v') ?? 0;
  }
}
