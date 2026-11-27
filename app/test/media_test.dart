import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dispatch_app/core/format.dart';
import 'package:dispatch_app/core/media.dart';
import 'package:flutter_test/flutter_test.dart';

/// 水印与签名图是留证可信度的地基：水印文本格式错、签名图导不出来，
/// 后端都会直接判无效。这里覆盖两条纯计算链路。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 1×1 的合法 PNG，够解码即可
  const pngBase64 =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

  group('水印文本', () {
    test('工单号与拍摄时间都要有，坐标可选', () {
      final text = buildWatermarkText(
        orderNo: 'WO20261125001',
        time: '2026-11-26 10:30:05',
        coordinate: '114.402315, 30.511286',
      );
      expect(text, contains('WO20261125001'));
      expect(text, contains('2026-11-26 10:30:05'));
      expect(text, contains('114.402315'));

      final noFix = buildWatermarkText(orderNo: 'WO1', time: '2026-11-26 10:30:05');
      expect(noFix.trim(), 'WO1 2026-11-26 10:30:05');
    });

    test('时间格式能通过服务端的时间正则', () {
      final text = buildWatermarkText(orderNo: 'WO1', time: fmtStamp(DateTime(2026, 1, 2, 3, 4, 5)));
      expect(text, contains('2026-01-02 03:04:05'));
      expect(RegExp(r'\d{4}[-/]\d{1,2}[-/]\d{1,2}|\d{1,2}:\d{2}').hasMatch(text), isTrue);
    });
  });

  group('照片水印', () {
    test('烧完水印仍是可解码的图片，并按 1080 宽输出', () async {
      final source = base64Decode(pngBase64);
      final stamped = await ImageComposer.watermarkPhoto(
        Uint8List.fromList(source),
        orderNo: 'WO20261125001',
        time: '2026-11-26 10:30:05',
        coordinate: '114.402315, 30.511286',
        address: '武汉市洪山区珞喻路 100 号光谷国际 3 单元 802',
      );
      expect(stamped, isNotEmpty);
      // 原图只有 8 像素，水印合成后会按最大宽度放大
      expect(stamped.length, greaterThan(source.length));

      final codec = await ui.instantiateImageCodec(stamped);
      final frame = await codec.getNextFrame();
      expect(frame.image.width, 1080);
      expect(frame.image.height, 1080);
    });
  });

  group('签名导出', () {
    test('笔迹导出为透明 PNG，尺寸按 2 倍图放大', () async {
      final strokes = <List<ui.Offset>>[
        [const ui.Offset(20, 120), const ui.Offset(60, 80), const ui.Offset(110, 130)],
        [const ui.Offset(130, 100), const ui.Offset(190, 100)],
      ];
      final png = await ImageComposer.signaturePng(strokes, size: const ui.Size(300, 180));
      expect(png, isNotEmpty);

      final codec = await ui.instantiateImageCodec(png);
      final frame = await codec.getNextFrame();
      expect(frame.image.width, (300 * 2.4).round());
      expect(frame.image.height, (180 * 2.4).round());
    });

    test('没有笔迹也能导出（页面会先拦住空签名）', () async {
      final png = await ImageComposer.signaturePng(const [], size: const ui.Size(200, 100));
      expect(png, isNotEmpty);
    });
  });
}
