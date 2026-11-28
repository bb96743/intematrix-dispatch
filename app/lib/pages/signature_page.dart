import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/media.dart';
import '../core/session.dart';
import '../main.dart';
import '../models/evidence.dart';
import '../models/order.dart';

/// 客户签名页：验收完成由客户手写确认，随工单一起存档。
///
/// 签名只能现场手写，不接受输入名字代替——一旦允许打字，
/// 这份"验收凭证"就失去了意义。
Future<bool> openSignaturePage(
  BuildContext context,
  Order order, {
  EvidenceSignature? existing,
}) async {
  final done = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (_) => SignaturePage(order: order, existing: existing),
      fullscreenDialog: true,
    ),
  );
  return done == true;
}

/// 画布必须自己抢下手势。
///
/// 页面外层是可滚动容器，它带一个垂直拖动识别器：竖着/斜着落笔时，
/// 滚动先满足 kTouchSlop（18）赢下手势竞技场，画布的 Pan 识别器要等到
/// kPanSlop（36）才认领，于是竖笔、斜笔被当成滚动吞掉，只剩横笔能落墨——
/// 真机上写一个字，画布上只出一条横线。
///
/// 这里在 pointer down 时直接 resolve(accepted)，画布必胜，滚动不再抢。
class _InkPanRecognizer extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class SignaturePage extends StatefulWidget {
  const SignaturePage({super.key, required this.order, this.existing});

  final Order order;
  final EvidenceSignature? existing;

  @override
  State<SignaturePage> createState() => _SignaturePageState();
}

class _SignaturePageState extends State<SignaturePage> {
  late final TextEditingController _name =
      TextEditingController(text: widget.existing?.customerName ?? widget.order.customerName);

  final List<List<Offset>> _strokes = [];
  Size _padSize = Size.zero;
  bool _busy = false;
  String _stage = '';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _hasInk => _strokes.any((s) => s.length > 1);

  void _start(DragStartDetails d) {
    setState(() => _strokes.add([d.localPosition]));
  }

  void _extend(DragUpdateDetails d) {
    if (_strokes.isEmpty) {
      return;
    }
    setState(() => _strokes.last.add(d.localPosition));
  }

  void _clear() {
    setState(_strokes.clear);
  }

  Future<void> _submit() async {
    if (_busy) {
      return;
    }
    final name = _name.text.trim();
    if (name.isEmpty) {
      toast(context, '请填写客户姓名', error: true);
      return;
    }
    if (!_hasInk) {
      toast(context, '请让客户在签名区手写签名', error: true);
      return;
    }
    setState(() {
      _busy = true;
      _stage = '正在导出签名…';
    });
    try {
      final png = await ImageComposer.signaturePng(_strokes, size: _padSize);
      if (!mounted) {
        return;
      }
      setState(() => _stage = '正在上传…');
      final up = await guard(() => Api.upload(
            '/api/files/upload',
            png,
            filename: 'sign_${widget.order.orderNo}_${DateTime.now().millisecondsSinceEpoch}.png',
          ));
      final url = asText(up['url']);
      if (url.isEmpty) {
        throw ApiException('签名上传失败：服务端没有返回图片地址');
      }
      await guard(() => Api.post(
            '/api/app/orders/${widget.order.id}/signature',
            body: {
              'customerName': name,
              'imageUrl': url,
              'deviceId': 'APP-${Session.techNo}',
            },
          ));
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        toast(context, e.message, error: true);
        setState(() {
          _busy = false;
          _stage = '';
        });
      }
    } on CaptureFailure catch (e) {
      if (mounted) {
        toast(context, e.message, error: true);
        setState(() {
          _busy = false;
          _stage = '';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return Scaffold(
      appBar: AppBar(
        title: const Text('客户签名'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : _clear,
            child: const Text('清除'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(Icons.assignment_turned_in_outlined,
                        size: 16, color: Color(0xFF1677FF)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '请客户验收后签名。签名将与照片、收费记录一起作为完工凭证存档，'
                      '工单 ${widget.order.orderNo} 提交后不可修改。',
                      style: const TextStyle(fontSize: 12, height: 1.55, color: Color(0xFF5A6472)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('签署人姓名',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _name,
                    enabled: !_busy,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(hintText: '客户姓名'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('签名区',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      const Spacer(),
                      Text(
                        _hasInk ? '已签 ${_strokes.length} 笔' : '请横屏或竖屏手写',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF8A94A6)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      _padSize = Size(constraints.maxWidth, 240);
                      return Container(
                        height: 240,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFBFCFE),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE3E8EF)),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: RawGestureDetector(
                            gestures: _busy
                                ? const <Type, GestureRecognizerFactory>{}
                                : <Type, GestureRecognizerFactory>{
                                    _InkPanRecognizer:
                                        GestureRecognizerFactoryWithHandlers<
                                            _InkPanRecognizer>(
                                      _InkPanRecognizer.new,
                                      (r) => r
                                        ..onStart = _start
                                        ..onUpdate = _extend,
                                    ),
                                  },
                            child: Stack(
                              children: [
                                CustomPaint(
                                  size: Size(constraints.maxWidth, 240),
                                  painter: _InkPainter(_strokes),
                                ),
                                if (!_hasInk)
                                  const Center(
                                    child: Text(
                                      '请客户在此签名',
                                      style: TextStyle(fontSize: 13, color: Color(0xFFC0C7D2)),
                                    ),
                                  ),
                                Positioned(
                                  left: 16,
                                  right: 16,
                                  bottom: 34,
                                  child: Container(height: 1, color: const Color(0xFFE3E8EF)),
                                ),
                                const Positioned(
                                  left: 16,
                                  bottom: 12,
                                  child: Text('客户签名',
                                      style: TextStyle(fontSize: 10.5, color: Color(0xFFB6BDC9))),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          if (existing != null) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text('已签署',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                        const Spacer(),
                        Text(
                          '${existing.customerName} · ${fmtDateTime(existing.signedAt)}',
                          style: const TextStyle(fontSize: 11, color: Color(0xFF8A94A6)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 96,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFBFCFE),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE9EEF5)),
                      ),
                      child: Image.network(
                        Api.fileUrl(existing.imageUrl),
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Center(
                          child: Text('签名图加载失败',
                              style: TextStyle(fontSize: 11.5, color: Color(0xFFB6BDC9))),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '重新签署会覆盖原签名，建议仅在客户要求补签时使用。',
                      style: TextStyle(fontSize: 11, color: Color(0xFF8A94A6)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Color(0xFFEDEFF3))),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy ? null : _clear,
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                  child: const Text('重写'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _busy ? null : _submit,
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                  child: Text(_busy ? (_stage.isEmpty ? '提交中…' : _stage) : '确认并提交签名'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.strokes);

  final List<List<Offset>> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF1A1A1A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    for (final stroke in strokes) {
      if (stroke.isEmpty) {
        continue;
      }
      if (stroke.length == 1) {
        canvas.drawCircle(stroke.first, 1.6, Paint()..color = const Color(0xFF1A1A1A));
        continue;
      }
      final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (var i = 1; i < stroke.length; i++) {
        path.lineTo(stroke[i].dx, stroke[i].dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _InkPainter oldDelegate) => true;
}
