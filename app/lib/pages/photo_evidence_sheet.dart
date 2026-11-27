import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/location.dart';
import '../core/media.dart';
import '../main.dart';
import '../models/evidence.dart';
import '../models/order.dart';

/// 过程照片：现场拍摄、自动烧水印、按安装前/安装后/现场分栏管理。
///
/// 水印不是"锦上添花"——后端把它当作留证是否可信的唯一依据，
/// 所以照片只能在这里拍，不能从相册选。
Future<bool> showPhotoEvidenceSheet(BuildContext context, Order order) async {
  final changed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => PhotoEvidenceSheet(order: order),
  );
  return changed == true;
}

class PhotoEvidenceSheet extends StatefulWidget {
  const PhotoEvidenceSheet({super.key, required this.order});

  final Order order;

  @override
  State<PhotoEvidenceSheet> createState() => _PhotoEvidenceSheetState();
}

class _PhotoEvidenceSheetState extends State<PhotoEvidenceSheet> {
  static const _types = ['BEFORE', 'AFTER', 'SITE'];

  List<EvidencePhoto> _photos = [];
  String _type = 'BEFORE';
  bool _loading = true;
  bool _busy = false;
  String _stage = '';
  String? _error;
  bool _changed = false;

  bool get _editable => widget.order.status == OrderStatus.inService;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await guard(() => Api.get('/api/app/orders/${widget.order.id}/photos'));
      if (!mounted) {
        return;
      }
      setState(() {
        _photos = (data as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(EvidencePhoto.fromJson)
            .toList();
        _loading = false;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = e.message;
      });
    }
  }

  List<EvidencePhoto> get _current => _photos.where((p) => p.photoType == _type).toList();

  int _countOf(String type) => _photos.where((p) => p.photoType == type).length;

  Future<void> _shoot() async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _stage = '正在获取定位…';
    });
    try {
      // 定位只是给水印补坐标，拿不到不影响拍照，不能因此挡住留证
      DeviceFix? fix;
      try {
        fix = await LocationService.currentFix().timeout(const Duration(seconds: 8));
      } catch (_) {
        fix = null;
      }
      if (!mounted) {
        return;
      }
      setState(() => _stage = '正在打开相机…');
      final raw = await CameraService.capture();
      if (!mounted) {
        return;
      }

      setState(() => _stage = '正在合成水印…');
      final now = DateTime.now();
      final stamp = fmtStamp(now);
      final coordinate = fix == null
          ? ''
          : '${fix.lng.toStringAsFixed(6)}, ${fix.lat.toStringAsFixed(6)}';
      final watermark = buildWatermarkText(
        orderNo: widget.order.orderNo,
        time: stamp,
        coordinate: coordinate,
      );

      final stamped = await ImageComposer.watermarkPhoto(
        raw,
        orderNo: widget.order.orderNo,
        time: stamp,
        coordinate: coordinate,
        address: widget.order.fullAddress,
      );
      if (!mounted) {
        return;
      }
      setState(() => _stage = '');

      final ok = await _preview(stamped);
      if (ok != true || !mounted) {
        return;
      }

      setState(() {
        _busy = true;
        _stage = '正在上传…';
      });
      final up = await guard(() => Api.upload(
            '/api/files/upload',
            stamped,
            filename: 'evidence_${now.millisecondsSinceEpoch}.png',
          ));
      final url = asText(up['url']);
      if (url.isEmpty) {
        throw ApiException('上传失败：服务端没有返回图片地址');
      }
      await guard(() => Api.post(
            '/api/app/orders/${widget.order.id}/photos',
            body: {
              'photoType': _type,
              'url': url,
              'watermarkText': watermark,
              'shotAt': toIsoLocal(now),
              if (fix != null) 'shotLng': fix.lng,
              if (fix != null) 'shotLat': fix.lat,
            },
          ));
      _changed = true;
      await _load();
      if (mounted) {
        toast(context, '${photoTypeLabel(_type)}照片已上传');
      }
    } on CaptureFailure catch (e) {
      if (!e.cancelled && mounted) {
        toast(context, e.message, error: true);
      }
    } on ApiException catch (e) {
      if (mounted) {
        toast(context, e.message, error: true);
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _stage = '';
        });
      }
    }
  }

  Future<bool?> _preview(Uint8List bytes) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                children: [
                  const Text('确认水印照片',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  const Spacer(),
                  Text('${photoTypeLabel(_type)} · ${widget.order.orderNo}',
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF8A94A6))),
                ],
              ),
            ),
            Flexible(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('重拍'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: const Text('使用这张'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete(EvidencePhoto photo) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除这张照片？'),
        content: Text('${photo.typeLabel} · ${fmtDateTime(photo.shotAt)}'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) {
      return;
    }
    try {
      await guard(() => Api.delete('/api/app/photos/${photo.id}'));
      _changed = true;
      await _load();
      if (mounted) {
        toast(context, '照片已删除');
      }
    } on ApiException catch (e) {
      if (mounted) {
        toast(context, e.message, error: true);
      }
    }
  }

  Future<void> _open(EvidencePhoto photo) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: InteractiveViewer(
                maxScale: 4,
                child: Image.network(
                  Api.fileUrl(photo.url),
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Padding(
                    padding: EdgeInsets.all(30),
                    child: Text('图片加载失败', style: TextStyle(color: Colors.white70)),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(photo.watermarkText,
                      style: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.5)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(photo.typeLabel,
                          style: const TextStyle(color: Colors.white54, fontSize: 11.5)),
                      const Spacer(),
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('关闭', style: TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final height = MediaQuery.of(context).size.height * 0.88;
    return Container(
      height: height,
      decoration: const BoxDecoration(
        color: Color(0xFFF4F6F9),
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFFD8DEE8),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
            child: Row(
              children: [
                const Text('过程照片',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(width: 8),
                Text('共 ${_photos.length} 张',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF8A94A6))),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(_changed),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: [
                for (final type in _types) ...[
                  _typeChip(type, scheme),
                  if (type != _types.last) const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Expanded(child: _grid(scheme)),
          _footer(scheme),
        ],
      ),
    );
  }

  Widget _typeChip(String type, ColorScheme scheme) {
    final selected = _type == type;
    final count = _countOf(type);
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _type = type),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? scheme.primary : Colors.white,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected ? scheme.primary : const Color(0xFFE3E8EF),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                photoTypeLabel(type),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? Colors.white : const Color(0xFF5A6472),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 12,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: selected ? Colors.white70 : const Color(0xFFA8B0BD),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _grid(ColorScheme scheme) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: TextStyle(color: scheme.error, fontSize: 13)),
            const SizedBox(height: 10),
            FilledButton.tonal(onPressed: _load, child: const Text('重试')),
          ],
        ),
      );
    }
    final items = _current;
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.photo_camera_outlined, size: 42, color: Color(0xFFC9D0DA)),
            const SizedBox(height: 10),
            Text(
              _editable ? '还没有${photoTypeLabel(_type)}照片' : '暂无${photoTypeLabel(_type)}照片',
              style: const TextStyle(fontSize: 13, color: Color(0xFF8A94A6)),
            ),
            const SizedBox(height: 4),
            Text(
              _editable ? '点下方按钮用相机拍摄，水印自动生成' : '只有服务中的工单可以补拍',
              style: const TextStyle(fontSize: 11.5, color: Color(0xFFB6BDC9)),
            ),
          ],
        ),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.86,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final photo = items[index];
        return GestureDetector(
          onTap: () => _open(photo),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(
                  color: const Color(0xFFE9EDF3),
                  child: Image.network(
                    Api.fileUrl(photo.url),
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Center(
                      child: Icon(Icons.broken_image_outlined, color: Color(0xFFB6BDC9)),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    color: const Color(0x99000000),
                    child: Text(
                      fmtDateTime(photo.shotAt).length > 11
                          ? fmtDateTime(photo.shotAt).substring(5)
                          : fmtDateTime(photo.shotAt),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 9.5, color: Colors.white),
                    ),
                  ),
                ),
                if (_editable)
                  Positioned(
                    right: 2,
                    top: 2,
                    child: GestureDetector(
                      onTap: () => _delete(photo),
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: Color(0x99000000),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close, size: 13, color: Colors.white),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _footer(ColorScheme scheme) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFEDEFF3))),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(Icons.info_outline, size: 13, color: Color(0xFF8A94A6)),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    _editable
                        ? '水印自动写入工单号、拍摄时间与坐标；安装前、安装后各需 1 张'
                        : '工单不在服务中，照片仅可查看；如需补拍请先开始服务',
                    style: const TextStyle(fontSize: 11, color: Color(0xFF8A94A6), height: 1.4),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _editable && !_busy ? _shoot : null,
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                icon: _busy
                    ? const SizedBox(
                        width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.photo_camera_outlined, size: 19),
                label: Text(_busy ? (_stage.isEmpty ? '处理中…' : _stage) : '拍摄${photoTypeLabel(_type)}照片'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
