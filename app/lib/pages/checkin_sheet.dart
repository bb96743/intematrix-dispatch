import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/location.dart';
import '../main.dart';
import '../models/order.dart';

/// 到场打卡。定位失败或被拒权限时走手动录入，录入值会以 deviceId=manual 上报，
/// 客服审核时能看出这一单的坐标不是设备直接采集的。
Future<bool> showCheckinSheet(BuildContext context, Order order) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (_) => _CheckinSheet(order: order),
  );
  return result == true;
}

class _CheckinSheet extends StatefulWidget {
  const _CheckinSheet({required this.order});

  final Order order;

  @override
  State<_CheckinSheet> createState() => _CheckinSheetState();
}

class _CheckinSheetState extends State<_CheckinSheet> {
  bool _locating = false;
  bool _submitting = false;
  bool _manual = false;
  String? _locateError;
  DeviceFix? _fix;
  CheckinResult? _result;

  final _lng = TextEditingController();
  final _lat = TextEditingController();
  final _accuracy = TextEditingController(text: '50');

  @override
  void dispose() {
    _lng.dispose();
    _lat.dispose();
    _accuracy.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _locateError = null;
    });
    try {
      final fix = await LocationService.currentFix();
      if (!mounted) {
        return;
      }
      setState(() {
        _fix = fix;
        _locating = false;
      });
    } on LocationFailure catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _locating = false;
        _locateError = e.message;
        // 权限被拒 / 没有定位能力时直接展开手动录入，别让师傅卡在这一步
        _manual = true;
      });
    }
  }

  DeviceFix? _manualFix() {
    final lng = double.tryParse(_lng.text.trim());
    final lat = double.tryParse(_lat.text.trim());
    if (lng == null || lat == null) {
      return null;
    }
    if (lng < -180 || lng > 180 || lat < -90 || lat > 90) {
      return null;
    }
    final acc = double.tryParse(_accuracy.text.trim()) ?? 50;
    return DeviceFix(
      lng: lng,
      lat: lat,
      accuracy: acc <= 0 ? 50 : acc,
      provider: 'manual',
      mock: false,
      manual: true,
    );
  }

  Future<void> _submit() async {
    final fix = _manual ? _manualFix() : _fix;
    if (fix == null) {
      toast(context, _manual ? '请填写有效的经纬度' : '请先获取当前位置', error: true);
      return;
    }
    setState(() => _submitting = true);
    try {
      final data = await guard(() => Api.post(
            '/api/app/orders/${widget.order.id}/checkin',
            body: {
              'lng': fix.lng,
              'lat': fix.lat,
              'accuracyM': fix.accuracy,
              'deviceId': fix.manual ? 'manual' : 'android',
              'mockLocation': fix.mock,
            },
          ));
      if (!mounted) {
        return;
      }
      setState(() {
        _submitting = false;
        _result = data is Map<String, dynamic> ? CheckinResult.fromJson(data) : null;
      });
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _submitting = false);
      toast(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: _result == null ? _form(scheme) : _resultView(_result!, scheme),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- 表单

  Widget _form(ColorScheme scheme) {
    final order = widget.order;
    final usable = _manual ? _manualFix() : _fix;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('到场打卡', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            const Spacer(),
            IconButton(
              onPressed: () => Navigator.of(context).pop(false),
              icon: const Icon(Icons.close, size: 20),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        Text(
          '打卡坐标由服务端与工单地址换算偏差，超过 500m 会判为异常并转客服审核。',
          style: TextStyle(fontSize: 12, height: 1.5, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F8FA),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1.5),
                    child: Icon(Icons.place_outlined, size: 15, color: Color(0xFF8A94A6)),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      order.fullAddress,
                      style: const TextStyle(fontSize: 12.5, height: 1.45, color: Color(0xFF23303F)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '工单坐标 ${order.lng.toStringAsFixed(6)}, ${order.lat.toStringAsFixed(6)}',
                style: const TextStyle(fontSize: 11, color: Color(0xFF8A94A6), fontFamily: 'monospace'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (!_manual) _locateBlock(scheme) else _manualBlock(scheme),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                _manual ? '手动录入会以「人工坐标」上报，客服可核验' : '定位由手机 GPS / 网络定位直接采集',
                style: TextStyle(fontSize: 11, color: scheme.outline),
              ),
            ),
            TextButton(
              onPressed: () => setState(() {
                _manual = !_manual;
                _locateError = null;
              }),
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              child: Text(_manual ? '改用自动定位' : '定位不准？手动录入'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _submitting || usable == null ? null : _submit,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
            child: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : Text(usable != null
                    ? '提交打卡'
                    : _manual
                        ? '请填写经纬度'
                        : '请先获取位置'),
          ),
        ),
      ],
    );
  }

  Widget _locateBlock(ColorScheme scheme) {
    if (_locating) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F8FA),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          children: [
            SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(width: 10),
            Text('正在定位，室外通常 10 秒内出结果…', style: TextStyle(fontSize: 12.5)),
          ],
        ),
      );
    }
    final fix = _fix;
    if (fix == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _locate,
              icon: const Icon(Icons.my_location, size: 18),
              label: const Text('获取当前位置'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
            ),
          ),
          if (_locateError != null) ...[
            const SizedBox(height: 8),
            Text(_locateError!, style: TextStyle(fontSize: 12, color: scheme.error)),
          ],
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F8EF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFB7E4CB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle, size: 16, color: Color(0xFF0F7B4F)),
              const SizedBox(width: 6),
              const Text(
                '已获取位置',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F7B4F)),
              ),
              const Spacer(),
              TextButton(
                onPressed: _locate,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                child: const Text('刷新', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            fix.coordinate,
            style: const TextStyle(fontSize: 12.5, fontFamily: 'monospace', color: Color(0xFF23303F)),
          ),
          const SizedBox(height: 3),
          Text(
            '精度 ±${fix.accuracy.toStringAsFixed(0)} 米 · 来源 ${fix.provider.isEmpty ? '未知' : fix.provider}'
            '${fix.mock ? ' · 疑似模拟定位' : ''}',
            style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
          ),
          if (fix.mock) ...[
            const SizedBox(height: 6),
            const Text(
              '检测到模拟定位，打卡会被判为异常，需客服审核通过后才能开工。',
              style: TextStyle(fontSize: 11.5, color: Color(0xFFAD6800)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _manualBlock(ColorScheme scheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_locateError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(_locateError!, style: TextStyle(fontSize: 12, color: scheme.error)),
          ),
        Row(
          children: [
            Expanded(child: _numField(_lng, '经度', '114.3')),
            const SizedBox(width: 10),
            Expanded(child: _numField(_lat, '纬度', '30.5')),
            const SizedBox(width: 10),
            SizedBox(width: 96, child: _numField(_accuracy, '精度(米)', '50')),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '按工单坐标填写会判为正常；坐标与工单差超 500m 会转异常审核。',
          style: TextStyle(fontSize: 11, color: scheme.outline),
        ),
      ],
    );
  }

  /// 三个坐标输入统一用「小标题 + 输入框」，不用 Material 浮动标签：
  /// 有值时标签会浮到边框外，窄宽度下还会被裁掉。
  Widget _numField(TextEditingController controller, String label, String hint) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 4),
          child: Text(label, style: const TextStyle(fontSize: 11.5, color: Color(0xFF8A94A6))),
        ),
        TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          style: const TextStyle(fontSize: 13),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: hint,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            hintStyle: const TextStyle(fontSize: 12, color: Color(0xFFB6BDC9)),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- 结果

  Widget _resultView(CheckinResult r, ColorScheme scheme) {
    final ok = !r.abnormal;
    final main = ok ? const Color(0xFF0F7B4F) : const Color(0xFFD46B08);
    final bg = ok ? const Color(0xFFE8F8EF) : const Color(0xFFFFF7E6);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('打卡结果', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: scheme.onSurface)),
            const Spacer(),
            IconButton(
              onPressed: () => Navigator.of(context).pop(true),
              icon: const Icon(Icons.close, size: 20),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(ok ? Icons.verified : Icons.report_problem, size: 18, color: main),
                  const SizedBox(width: 6),
                  Text(
                    ok ? '打卡成功' : '打卡异常',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: main),
                  ),
                  const Spacer(),
                  if (!ok)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        r.auditStatusLabel.isEmpty ? '待审核' : r.auditStatusLabel,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: main),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              _kv('打卡时间', fmtDateTime(r.checkinAt)),
              _kv('偏差', '${r.deviationM.toStringAsFixed(0)} 米（精度 ±${r.accuracyM.toStringAsFixed(0)} 米）'),
              if (r.addressText.isNotEmpty) _kv('上报地址', r.addressText),
              if (r.abnormalReason.isNotEmpty) _kv('异常原因', r.abnormalReason),
              if (r.auditRemark.isNotEmpty) _kv('审核意见', r.auditRemark),
              if (r.tip.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  r.tip,
                  style: const TextStyle(fontSize: 12, height: 1.5, color: Color(0xFF5A6472)),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                child: const Text('返回工单'),
              ),
            ),
            if (!r.blocking) ...[
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: _startService,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                    backgroundColor: const Color(0xFF0F7B4F),
                  ),
                  child: const Text('开始服务'),
                ),
              ),
            ],
          ],
        ),
        if (r.blocking)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              '异常打卡需客服审核通过后才能点「开始服务」，可先联系客服催审。',
              style: TextStyle(fontSize: 11.5, color: scheme.outline, height: 1.5),
            ),
          ),
      ],
    );
  }

  Future<void> _startService() async {
    try {
      await guard(() => Api.post('/api/app/orders/${widget.order.id}/start'));
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
      toast(context, '已开始服务，记得拍安装前后照片');
    } on ApiException catch (e) {
      if (mounted) {
        toast(context, e.message, error: true);
      }
    }
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 62,
            child: Text(k, style: const TextStyle(fontSize: 12, color: Color(0xFF8A94A6))),
          ),
          Expanded(
            child: Text(
              v,
              style: const TextStyle(fontSize: 12, height: 1.45, color: Color(0xFF23303F)),
            ),
          ),
        ],
      ),
    );
  }
}
