import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../main.dart';
import '../models/order.dart';
import '../widgets/order_status_chip.dart';
import 'checkin_sheet.dart';

/// 工单详情。师傅现场只带手机，这一屏要能回答三个问题：
/// 客户在哪、还差什么、现在能做什么。
class OrderDetailPage extends StatefulWidget {
  const OrderDetailPage({super.key, required this.orderId, this.fallback});

  final String orderId;

  /// 列表页已有数据，先渲染出来避免白屏
  final Order? fallback;

  @override
  State<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends State<OrderDetailPage> {
  Order? _order;
  List<OrderEvent> _events = [];
  EvidenceSummary? _evidence;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _order = widget.fallback;
    _loading = widget.fallback == null;
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await guard(() => Api.get('/api/app/orders/${widget.orderId}'));
      if (!mounted) {
        return;
      }
      setState(() {
        _order = data is Map<String, dynamic> ? Order.fromJson(data) : _order;
        _loading = false;
        _error = null;
      });
      // 时间轴与证据失败不影响主信息展示，静默降级
      final results = await Future.wait([
        guard(() => Api.get('/api/app/orders/${widget.orderId}/timeline')).catchError((_) => null),
        guard(() => Api.get('/api/app/orders/${widget.orderId}/evidence')).catchError((_) => null),
      ]);
      if (!mounted) {
        return;
      }
      final timeline = results[0];
      final evidence = results[1];
      setState(() {
        if (timeline is List) {
          _events = timeline
              .whereType<Map<String, dynamic>>()
              .map(OrderEvent.fromJson)
              .toList()
              .reversed
              .toList();
        }
        if (evidence is Map<String, dynamic>) {
          _evidence = EvidenceSummary.fromJson(evidence);
        }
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

  // ---------------------------------------------------------------- 动作

  Future<void> _act(Future<void> Function() action, String okText) async {
    setState(() => _busy = true);
    try {
      await guard(action);
      if (!mounted) {
        return;
      }
      _changed = true;
      toast(context, okText);
      await _load();
    } on ApiException catch (e) {
      if (mounted) {
        toast(context, e.message, error: true);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _accept() => _act(
        () => Api.post('/api/app/orders/${widget.orderId}/accept'),
        '已接单，出发前请核对地址与配件',
      );

  Future<void> _reject() async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('拒单'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          autofocus: true,
          decoration: const InputDecoration(hintText: '拒单原因（必填，客服据此改派）'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(null), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.isNotEmpty) {
                Navigator.of(ctx).pop(text);
              }
            },
            child: const Text('确认拒单'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason == null || !mounted) {
      return;
    }
    await _act(
      () => Api.post('/api/app/orders/${widget.orderId}/reject', body: {'reason': reason}),
      '已拒单，工单退回派工台',
    );
  }

  Future<void> _depart() async {
    final order = _order;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认出发？'),
        content: Text('请核对地址与需带配件再出发。\n\n${order?.fullAddress ?? ''}'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('再等等')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('已出发')),
        ],
      ),
    );
    if (ok != true || !mounted) {
      return;
    }
    await _act(
      () => Api.post('/api/app/orders/${widget.orderId}/depart'),
      '已出发，路上注意安全',
    );
  }

  Future<void> _checkin() async {
    final order = _order;
    if (order == null) {
      return;
    }
    final done = await showCheckinSheet(context, order);
    if (done && mounted) {
      _changed = true;
      await _load();
    }
  }

  Future<void> _start() => _act(
        () => Api.post('/api/app/orders/${widget.orderId}/start'),
        '已开始服务，记得拍安装前后照片',
      );

  Future<void> _complete() async {
    final ev = _evidence;
    if (ev != null && !ev.completable) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('还差这些才能完工'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final m in ev.missing)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('· ', style: TextStyle(fontWeight: FontWeight.w700)),
                      Expanded(child: Text(m, style: const TextStyle(fontSize: 13.5, height: 1.5))),
                    ],
                  ),
                ),
              const SizedBox(height: 6),
              const Text(
                '照片、客户签名、收款登记将在下一阶段接入 App，补齐后即可直接提交完工。',
                style: TextStyle(fontSize: 12, color: Color(0xFF8A94A6)),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('知道了')),
          ],
        ),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认提交完工？'),
        content: const Text('提交后工单进入已完成，客服会做回访确认。'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('再看看')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('提交完工')),
        ],
      ),
    );
    if (ok != true || !mounted) {
      return;
    }
    await _act(() => Api.post('/api/app/orders/${widget.orderId}/complete'), '工单已完工');
  }

  Future<void> _copy(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      toast(context, '$label已复制');
    }
  }

  // ---------------------------------------------------------------- 渲染

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final order = _order;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(_changed);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(order?.orderNo ?? '工单详情'),
          titleTextStyle: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
            fontFamily: 'monospace',
            color: Color(0xFF23303F),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).pop(_changed),
          ),
          actions: [
            IconButton(tooltip: '刷新', onPressed: _load, icon: const Icon(Icons.refresh)),
          ],
        ),
        body: _body(scheme),
        bottomNavigationBar: order == null ? null : _bottomBar(order),
      ),
    );
  }

  Widget _body(ColorScheme scheme) {
    final order = _order;
    if (_loading && order == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (order == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error ?? '工单加载失败', style: TextStyle(color: scheme.error)),
            const SizedBox(height: 12),
            FilledButton.tonal(onPressed: _load, child: const Text('重试')),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          _statusCard(order, scheme),
          const SizedBox(height: 10),
          _customerCard(order, scheme),
          const SizedBox(height: 10),
          _demandCard(order, scheme),
          const SizedBox(height: 10),
          _evidenceCard(order, scheme),
          const SizedBox(height: 10),
          _timelineCard(scheme),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(_error!, style: TextStyle(fontSize: 12, color: scheme.error)),
          ],
        ],
      ),
    );
  }

  Widget _sectionCard({required List<Widget> children, EdgeInsets? padding}) {
    return Card(
      child: Padding(
        padding: padding ?? const EdgeInsets.fromLTRB(14, 13, 14, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      ),
    );
  }

  Widget _title(String text, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Text(text, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }

  Widget _statusCard(Order o, ColorScheme scheme) {
    final (fg, bg) = OrderStatusChip.colorsOf(o.status);
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 15),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: fg.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                o.statusLabel,
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: fg),
              ),
              const Spacer(),
              if (o.dispatchCount > 1)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    '第 ${o.dispatchCount} 次派单',
                    style: TextStyle(fontSize: 11, color: fg),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            o.statusHint,
            style: TextStyle(fontSize: 12.5, height: 1.5, color: fg.withValues(alpha: 0.85)),
          ),
          if (o.stepIndex >= 0) ...[
            const SizedBox(height: 14),
            _Steps(
              current: o.stepIndex,
              times: [o.dispatchedAt, o.acceptedAt, o.departedAt, o.arrivedAt, o.finishedAt],
              color: fg,
            ),
          ],
        ],
      ),
    );
  }

  Widget _customerCard(Order o, ColorScheme scheme) {
    return _sectionCard(children: [
      _title(
        '客户与地址',
        trailing: Text(
          o.technicianName.isEmpty ? '' : '当前师傅 ${o.technicianName}',
          style: TextStyle(fontSize: 11.5, color: scheme.outline),
        ),
      ),
      Row(
        children: [
          Text(
            o.customerName.isEmpty ? '客户' : o.customerName,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 10),
          Icon(Icons.phone_outlined, size: 14, color: scheme.outline),
          const SizedBox(width: 3),
          Text(o.customerPhone, style: const TextStyle(fontSize: 13, color: Color(0xFF5A6472))),
          const SizedBox(width: 4),
          InkWell(
            onTap: () => _copy(o.customerPhone, '手机号'),
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(
                '复制',
                style: TextStyle(fontSize: 11.5, color: scheme.primary),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F8FA),
          borderRadius: BorderRadius.circular(10),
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
                    o.fullAddress,
                    style: const TextStyle(fontSize: 13, height: 1.5, color: Color(0xFF23303F)),
                  ),
                ),
                InkWell(
                  onTap: () => _copy(o.fullAddress, '地址'),
                  child: const Padding(
                    padding: EdgeInsets.only(left: 6),
                    child: Icon(Icons.copy_all_outlined, size: 15, color: Color(0xFF8A94A6)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '坐标 ${o.lng.toStringAsFixed(6)}, ${o.lat.toStringAsFixed(6)}　到场打卡会与之比对偏差',
              style: const TextStyle(fontSize: 11, color: Color(0xFF8A94A6)),
            ),
          ],
        ),
      ),
    ]);
  }

  Widget _demandCard(Order o, ColorScheme scheme) {
    return _sectionCard(children: [
      _title('服务需求'),
      _kv('产品类型', o.productType),
      _kv('服务类型', o.serviceType),
      _kv('期望时间', fmtDateTime(o.requireTime)),
      if (o.remark.isNotEmpty) _kv('客户备注', o.remark),
      const Divider(height: 20),
      Row(
        children: [
          Expanded(child: _fee('上门费', o.doorFee)),
          Expanded(child: _fee('材料费', o.materialFee)),
          Expanded(child: _fee('合计', o.totalFee, bold: true)),
        ],
      ),
    ]);
  }

  Widget _fee(String label, double value, {bool bold = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11.5, color: Color(0xFF8A94A6))),
        const SizedBox(height: 3),
        Text(
          money(value),
          style: TextStyle(
            fontSize: bold ? 15.5 : 14,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            color: bold ? const Color(0xFF23303F) : const Color(0xFF5A6472),
          ),
        ),
      ],
    );
  }

  Widget _kv(String k, String v) {
    if (v.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 66,
            child: Text(k, style: const TextStyle(fontSize: 12.5, color: Color(0xFF8A94A6))),
          ),
          Expanded(
            child: Text(
              v,
              style: const TextStyle(fontSize: 12.5, height: 1.5, color: Color(0xFF23303F)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _evidenceCard(Order o, ColorScheme scheme) {
    final ev = _evidence;
    final checkin = ev?.checkin;
    return _sectionCard(children: [
      _title(
        '完工留证',
        trailing: ev == null
            ? null
            : Text(
                ev.completable ? '已满足完工条件' : '还差 ${ev.missing.length} 项',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: ev.completable ? const Color(0xFF0F7B4F) : const Color(0xFFD46B08),
                ),
              ),
      ),
      _checkRow(
        title: '到场打卡',
        done: checkin != null && !checkin.blocking,
        detail: checkin == null
            ? '未打卡'
            : '偏差 ${checkin.deviationM.toStringAsFixed(0)}m · ${checkin.statusLabel}'
                '${checkin.pendingAudit ? ' · 待审核' : ''}',
        warn: checkin?.blocking == true,
        scheme: scheme,
      ),
      _checkRow(
        title: '安装前后照片',
        done: ev != null && ev.beforeCount > 0 && ev.afterCount > 0,
        detail: ev == null ? '—' : '前 ${ev.beforeCount} 张 · 后 ${ev.afterCount} 张',
        scheme: scheme,
      ),
      _checkRow(
        title: '客户签名',
        done: ev?.hasSignature == true,
        detail: ev?.hasSignature == true ? '已签署' : '未签署',
        scheme: scheme,
      ),
      _checkRow(
        title: '收款登记',
        done: ev?.hasCharge == true,
        detail: ev?.hasCharge == true ? '已登记' : '未登记',
        scheme: scheme,
        last: true,
      ),
      if (ev != null && ev.missing.isNotEmpty) ...[
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final m in ev.missing)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7E6),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(m, style: const TextStyle(fontSize: 11.5, color: Color(0xFFAD6800))),
              ),
          ],
        ),
      ],
    ]);
  }

  Widget _checkRow({
    required String title,
    required bool done,
    required String detail,
    required ColorScheme scheme,
    bool warn = false,
    bool last = false,
  }) {
    final color = done
        ? const Color(0xFF0F7B4F)
        : warn
            ? const Color(0xFFD46B08)
            : const Color(0xFFB6BDC9);
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 9),
      child: Row(
        children: [
          Icon(done ? Icons.check_circle : Icons.circle_outlined, size: 15, color: color),
          const SizedBox(width: 7),
          Text(title, style: const TextStyle(fontSize: 12.5)),
          const Spacer(),
          Flexible(
            child: Text(
              detail,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: done ? color : scheme.outline),
            ),
          ),
        ],
      ),
    );
  }

  Widget _timelineCard(ColorScheme scheme) {
    if (_events.isEmpty) {
      return const SizedBox.shrink();
    }
    return _sectionCard(children: [
      _title('流转记录'),
      for (var i = 0; i < _events.length; i++)
        _eventRow(_events[i], scheme, last: i == _events.length - 1),
    ]);
  }

  Widget _eventRow(OrderEvent e, ColorScheme scheme, {required bool last}) {
    final client = switch (e.client) {
      'APP' => '师傅端',
      'ADMIN' => '后台',
      _ => '系统',
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 7,
                height: 7,
                margin: const EdgeInsets.only(top: 5),
                decoration: BoxDecoration(
                  color: last ? scheme.primary : const Color(0xFFC9D0DA),
                  shape: BoxShape.circle,
                ),
              ),
              if (!last)
                Expanded(
                  child: Container(width: 1, color: const Color(0xFFE8EBF0), margin: const EdgeInsets.symmetric(vertical: 2)),
                ),
            ],
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        e.toStatus.isEmpty ? '事件' : e.toStatus,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        e.operatorName.isEmpty ? client : e.operatorName,
                        style: TextStyle(fontSize: 11, color: scheme.outline),
                      ),
                      const Spacer(),
                      Text(
                        fmtDateTime(e.createdAt),
                        style: const TextStyle(fontSize: 10.5, color: Color(0xFFB6BDC9)),
                      ),
                    ],
                  ),
                  if (e.remark.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        e.remark,
                        style: const TextStyle(fontSize: 11.5, height: 1.45, color: Color(0xFF5A6472)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget? _bottomBar(Order o) {
    final buttons = <Widget>[];
    switch (o.status) {
      case OrderStatus.dispatched:
        buttons.add(Expanded(
          child: OutlinedButton(
            onPressed: _busy ? null : _reject,
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
            child: const Text('拒单'),
          ),
        ));
        buttons.add(const SizedBox(width: 10));
        buttons.add(Expanded(
          flex: 2,
          child: FilledButton(
            onPressed: _busy ? null : _accept,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
            child: const Text('接单'),
          ),
        ));
      case OrderStatus.accepted:
        buttons.add(Expanded(
          child: FilledButton.icon(
            onPressed: _busy ? null : _depart,
            icon: const Icon(Icons.navigation_outlined, size: 18),
            label: const Text('出发前往'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
          ),
        ));
      case OrderStatus.onTheWay:
        final blocking = _evidence?.checkin?.blocking == true;
        final checkedIn = _evidence?.checkin != null;
        if (checkedIn && !blocking) {
          buttons.add(Expanded(
            child: OutlinedButton(
              onPressed: _busy ? null : _checkin,
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
              child: const Text('重新打卡'),
            ),
          ));
          buttons.add(const SizedBox(width: 10));
          buttons.add(Expanded(
            flex: 2,
            child: FilledButton(
              onPressed: _busy ? null : _start,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                backgroundColor: const Color(0xFF0F7B4F),
              ),
              child: const Text('开始服务'),
            ),
          ));
        } else {
          buttons.add(Expanded(
            child: FilledButton.icon(
              onPressed: _busy ? null : _checkin,
              icon: const Icon(Icons.my_location, size: 18),
              label: Text(checkedIn ? '异常待审，重新打卡' : '到场打卡'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                backgroundColor: const Color(0xFF722ED1),
              ),
            ),
          ));
        }
      case OrderStatus.inService:
        buttons.add(Expanded(
          child: FilledButton(
            onPressed: _busy ? null : _complete,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
            child: const Text('提交完工'),
          ),
        ));
      default:
        return null;
    }
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFEDEFF3))),
        ),
        child: Row(children: buttons),
      ),
    );
  }
}

/// 五段进度：接单 → 出发 → 到场 → 服务 → 完工
class _Steps extends StatelessWidget {
  const _Steps({required this.current, required this.times, required this.color});

  final int current;
  final List<String> times;
  final Color color;

  static const _labels = ['接单', '出发', '到场', '服务', '完工'];

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < _labels.length; i++)
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    if (i > 0)
                      Expanded(
                        child: Container(
                          height: 2,
                          color: i <= current ? color.withValues(alpha: 0.55) : Colors.white,
                        ),
                      ),
                    Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: i <= current ? color : Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: i <= current ? color : color.withValues(alpha: 0.35),
                          width: 1.5,
                        ),
                      ),
                      child: i <= current
                          ? const Icon(Icons.check, size: 10, color: Colors.white)
                          : null,
                    ),
                    if (i < _labels.length - 1)
                      Expanded(
                        child: Container(
                          height: 2,
                          color: i < current ? color.withValues(alpha: 0.55) : Colors.white,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _labels[i],
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: i == current ? FontWeight.w700 : FontWeight.w400,
                    color: i <= current ? color : color.withValues(alpha: 0.6),
                  ),
                ),
                if (i < times.length && times[i].isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(
                      fmtDateTime(times[i]).length > 11
                          ? fmtDateTime(times[i]).substring(5)
                          : fmtDateTime(times[i]),
                      style: TextStyle(fontSize: 9, color: color.withValues(alpha: 0.65)),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
