import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

/// 拍照失败：没有相机、权限被拒、用户取消都走这里，页面统一提示。
class CaptureFailure implements Exception {
  CaptureFailure(this.message, {this.code, this.cancelled = false});

  final String message;
  final String? code;

  /// 用户主动取消，不该弹错误提示
  final bool cancelled;

  @override
  String toString() => message;
}

/// 相机桥：调用系统相机 App 拍一张原图，回到页面后再由 Dart 侧烧水印。
///
/// 不引 camera 插件：它要自己接管预览与生命周期，政企定制机型上兼容性差；
/// 系统相机是用户最熟悉的取景器，还能顺带用到各家厂商的夜景算法。
class CameraService {
  CameraService._();

  static const MethodChannel _channel = MethodChannel('tech.intematrix.dispatch/camera');

  static Future<Uint8List> capture() async {
    try {
      final map = await _channel
          .invokeMapMethod<String, dynamic>('capture')
          .timeout(const Duration(minutes: 3));
      final bytes = map?['bytes'];
      if (bytes is Uint8List && bytes.isNotEmpty) {
        return bytes;
      }
      throw CaptureFailure('相机没有返回照片，请重试');
    } on MissingPluginException {
      throw CaptureFailure('当前环境无法调用相机，请用真机拍摄', code: 'no_plugin');
    } on PlatformException catch (e) {
      throw CaptureFailure(
        e.message ?? '拍照失败',
        code: e.code,
        cancelled: e.code == 'cancelled',
      );
    } on TimeoutException {
      throw CaptureFailure('拍照超时，请重试', code: 'timeout');
    }
  }
}

/// 水印文本：工单号 + 拍摄时间必填（服务端据此判定留证是否可信），坐标有就带。
String buildWatermarkText({
  required String orderNo,
  required String time,
  String coordinate = '',
}) =>
    [orderNo, time, if (coordinate.isNotEmpty) coordinate].join(' ');

/// 图片合成：给照片烧水印、把手写笔迹导出成 PNG。
/// 全部走 dart:ui，不依赖任何图像处理插件。
class ImageComposer {
  ImageComposer._();

  /// 把工单号、拍摄时间、坐标烧进照片左下角。
  ///
  /// 服务端会校验水印文本必须同时包含工单号与时间，所以这里不做"可选水印"，
  /// 一旦缺字段就是无效留证。
  static Future<Uint8List> watermarkPhoto(
    Uint8List source, {
    required String orderNo,
    required String time,
    String coordinate = '',
    String address = '',
    int maxWidth = 1080,
  }) async {
    final codec = await ui.instantiateImageCodec(
      source,
      targetWidth: maxWidth,
    );
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final width = image.width.toDouble();
    final height = image.height.toDouble();

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawImage(image, ui.Offset.zero, ui.Paint());

    // 字号跟着图宽走，竖拍横拍都不会过大或看不清
    final unit = width / 1080;
    final titleSize = (30 * unit).clamp(16.0, 34.0);
    final bodySize = (23 * unit).clamp(12.0, 26.0);

    final lines = <TextPainter>[
      _text('工单 $orderNo', size: titleSize, bold: true),
      _text(time, size: bodySize),
      if (coordinate.isNotEmpty) _text('坐标 $coordinate', size: bodySize),
      if (address.isNotEmpty) _text(address, size: bodySize, maxWidth: width * 0.72),
    ];

    final pad = (18 * unit).clamp(10.0, 22.0);
    final gap = (6 * unit).clamp(3.0, 8.0);
    var blockWidth = 0.0;
    var blockHeight = 0.0;
    for (final line in lines) {
      if (line.width > blockWidth) {
        blockWidth = line.width;
      }
      blockHeight += line.height + gap;
    }
    blockHeight -= gap;

    final rect = ui.Rect.fromLTWH(
      pad * 0.9,
      height - blockHeight - pad * 2.4,
      blockWidth + pad * 1.7,
      blockHeight + pad * 1.4,
    );
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(rect, ui.Radius.circular(8 * unit)),
      ui.Paint()..color = const ui.Color(0xB3000000),
    );

    var y = rect.top + pad * 0.7;
    for (final line in lines) {
      line.paint(canvas, ui.Offset(rect.left + pad * 0.85, y));
      y += line.height + gap;
    }

    final picture = recorder.endRecording();
    final stamped = await picture.toImage(image.width, image.height);
    final data = await stamped.toByteData(format: ui.ImageByteFormat.png);
    picture.dispose();
    stamped.dispose();
    image.dispose();
    if (data == null) {
      throw CaptureFailure('水印合成失败，请重拍');
    }
    return data.buffer.asUint8List();
  }

  /// 手写笔迹导出成透明 PNG，后台直接叠在工单详情里
  static Future<Uint8List> signaturePng(
    List<List<Offset>> strokes, {
    required Size size,
    double pixelRatio = 2.4,
    Color color = const Color(0xFF1A1A1A),
    double strokeWidth = 3,
  }) async {
    final width = (size.width * pixelRatio).round();
    final height = (size.height * pixelRatio).round();
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.scale(pixelRatio);

    final paint = ui.Paint()
      ..color = color
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = ui.StrokeCap.round
      ..strokeJoin = ui.StrokeJoin.round
      ..isAntiAlias = true;

    for (final stroke in strokes) {
      if (stroke.length == 1) {
        // 单点也要看得见，画成一个小圆
        canvas.drawCircle(stroke.first, strokeWidth / 2, ui.Paint()..color = color);
        continue;
      }
      final path = ui.Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (var i = 1; i < stroke.length; i++) {
        final prev = stroke[i - 1];
        final cur = stroke[i];
        // 用中点做二次贝塞尔，手势采样稀疏时曲线也不会有折角
        path.quadraticBezierTo(prev.dx, prev.dy, (prev.dx + cur.dx) / 2, (prev.dy + cur.dy) / 2);
      }
      path.lineTo(stroke.last.dx, stroke.last.dy);
      canvas.drawPath(path, paint);
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    picture.dispose();
    image.dispose();
    if (data == null) {
      throw CaptureFailure('签名图导出失败，请重签');
    }
    return data.buffer.asUint8List();
  }

  static TextPainter _text(
    String text, {
    required double size,
    bool bold = false,
    double? maxWidth,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: const Color(0xFFFFFFFF),
          fontSize: size,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          height: 1.25,
          shadows: const [
            Shadow(color: Color(0x99000000), blurRadius: 3, offset: Offset(0, 1)),
          ],
        ),
      ),
      maxLines: 1,
      ellipsis: '…',
      textDirection: ui.TextDirection.ltr,
    );
    painter.layout(maxWidth: maxWidth ?? double.infinity);
    return painter;
  }
}
