import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../main.dart';
import '../models/order.dart';
import '../widgets/order_status_chip.dart';
import 'checkin_sheet.dart';
import 'order_detail_page.dart';

/// 工单页：师傅每天真正的主入口。
/// 三档队列对应师傅的三段动作——接单、在路上、收尾。
class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => OrdersPageState();
}

class _Queue {
  const _Queue(this.label, this.statuses, this.tip);

  final String label;

  /// 逗号分隔，后端按 IN 查询
  final String statuses;
  final String tip;
}

const List<_Queue> _queues = [
  _Queue('待接单', 'DISPATCHED', '客服已派单，24 小时内不处理会被改派'),
  _Queue('进行中', 'ACCEPTED,ON_THE_WAY,IN_SERVICE', '按「出发 → 到场打卡 → 开始服务 → 完工」推进'),
  _Queue('已完成', 'COMPLETED,REVISITED', '等客户回访确认，材料费与门费以客服核定为准'),
];

class OrdersPageState extends State<OrdersPage> {
  int _queue = 0;
  List<Order> _orders = [];
  bool _loading = true;
  String? _error;
  Map<String, int> _summary = {};

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = _orders.isEmpty;
      _error = null;
    });
    try {
      final data = await guard(() => Api.get('/api/app/orders/mine',
          query: {'status': _queues[_queue].statuses}));
      final list = (data as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Order.fromJson)
          .toList();
      final summary = await guard(() => Api.get('/api/app/home/summary'));
      if (!mounted) {
        return;
      }
      setState(() {
        _orders = list;
        _loading = false;
        if (summary is Map<String, dynamic>) {
          _summary = summary.map((k, v) => MapEntry(k, asInt(v)));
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

  int _countOf(int i) {
    if (_summary.isEmpty) {
      return 0;
    }
    return switch (i) {
      0 => asInt(_summary['pendingCount']),
      1 => asInt(_summary['acceptedCount']) +
          asInt(_summary['onTheWayCount']) +
          asInt(_summary['inServiceCount']),
      _ => asInt(_summary['completedCount']),
    };
  }

  void _switchQueue(int i) {
    if (i == _queue) {
      return;
    }
    setState(() {
      _queue = i;
      _orders = [];
      _loading = true;
    });
    reload();
  }

  // ---------------------------------------------------------------- 动作

  Future<void> _run(Future<void> Function() action, String okText) async {
    try {
      await guard(action);
      if (!mounted) {
        return;
      }
      toast(context, okText);
      await reload();
    } on ApiException catch (e) {
      if (mounted) {
        toast(context, e.message, error: true);
      }
    }
  }

  Future<void> _accept(Order o) => _run(
        () => Api.post('/api/app/orders/${o.id}/accept'),
        '已接单：${o.orderNo}',
      );

  Future<void> _depart(Order o) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认出发？'),
        content: Text('请核对地址与需带配件再出发。\n\n${o.fullAddress}'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('再等等')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('已出发')),
        ],
      ),
    );
    if (ok != true || !mounted) {
      return;
    }
    await _run(() => Api.post('/api/app/orders/${o.id}/depart'), '已出发，路上注意安全');
  }

  Future<void> _reject(Order o) async {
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
              if (text.isEmpty) {
                return;
              }
              Navigator.of(ctx).pop(text);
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
    await _run(
      () => Api.post('/api/app/orders/${o.id}/reject', body: {'reason': reason}),
      '已拒单，工单退回派工台',
    );
  }

  Future<void> _checkin(Order o) async {
    final done = await showCheckinSheet(context, o);
    if (done && mounted) {
      await reload();
    }
  }

  Future<void> _openDetail(Order o) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => OrderDetailPage(orderId: o.id, fallback: o)),
    );
    if (changed == true && mounted) {
      await reload();
    }
  }

  // ---------------------------------------------------------------- 渲染

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的工单'),
        actions: [
          IconButton(tooltip: '刷新', onPressed: reload, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (var i = 0; i < _queues.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(_countOf(i) > 0 ? '${_queues[i].label} ${_countOf(i)}' : _queues[i].label),
                      selected: _queue == i,
                      showCheckmark: false,
                      labelStyle: TextStyle(
                        fontSize: 13,
                        fontWeight: _queue == i ? FontWeight.w600 : FontWeight.w400,
                        color: _queue == i ? scheme.primary : const Color(0xFF5A6472),
                      ),
                      onSelected: (_) => _switchQueue(i),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(child: _body(scheme)),
        ],
      ),
    );
  }

  Widget _body(ColorScheme scheme) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off, size: 40, color: scheme.outline),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: scheme.error)),
              const SizedBox(height: 16),
              FilledButton.tonal(onPressed: reload, child: const Text('重试')),
            ],
          ),
        ),
      );
    }
    if (_orders.isEmpty) {
      return RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          children: [
            SizedBox(
              height: 380,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.assignment_outlined, size: 44, color: scheme.outlineVariant),
                    const SizedBox(height: 12),
                    Text(
                      _queue == 0 ? '暂无待接工单' : _queue == 1 ? '没有进行中的工单' : '还没有完成的工单',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _queues[_queue].tip,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: scheme.outline),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: reload,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: _orders.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) => _card(_orders[i], scheme),
      ),
    );
  }

  Widget _card(Order o, ColorScheme scheme) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetail(o),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    o.orderNo,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontFamily: 'monospace',
                      color: Color(0xFF8A94A6),
                      letterSpacing: 0.4,
                    ),
                  ),
                  const Spacer(),
                  OrderStatusChip(status: o.status, label: o.statusLabel),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    o.customerName.isEmpty ? '客户' : o.customerName,
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 8),
                  if (o.customerPhone.isNotEmpty)
                    Text(
                      o.customerPhone,
                      style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
                    ),
                  const Spacer(),
                  if (o.dispatchCount > 1)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF1F0),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '改派 ${o.dispatchCount - 1} 次',
                        style: const TextStyle(fontSize: 10.5, color: Color(0xFFCF1322)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 7),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1.5),
                    child: Icon(Icons.place_outlined, size: 14, color: scheme.outline),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      o.fullAddress,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, height: 1.45, color: Color(0xFF5A6472)),
                    ),
                  ),
                ],
              ),
              if (o.requireTime.isNotEmpty) ...[
                const SizedBox(height: 5),
                Row(
                  children: [
                    Icon(Icons.schedule, size: 13, color: scheme.outline),
                    const SizedBox(width: 4),
                    Text(
                      '期望 ${fmtDateTime(o.requireTime)}',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF5A6472)),
                    ),
                    const Spacer(),
                    Text(
                      money(o.totalFee),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF23303F),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 11),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      o.statusHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: scheme.outline),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ..._actions(o, scheme),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _actions(Order o, ColorScheme scheme) {
    switch (o.status) {
      case OrderStatus.dispatched:
        return [
          TextButton(
            onPressed: () => _reject(o),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              foregroundColor: const Color(0xFF8A94A6),
            ),
            child: const Text('拒单'),
          ),
          const SizedBox(width: 6),
          FilledButton(
            onPressed: () => _accept(o),
            style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
            child: const Text('接单'),
          ),
        ];
      case OrderStatus.accepted:
        return [
          FilledButton.icon(
            onPressed: () => _depart(o),
            icon: const Icon(Icons.navigation_outlined, size: 16),
            label: const Text('出发'),
            style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
          ),
        ];
      case OrderStatus.onTheWay:
        return [
          FilledButton.icon(
            onPressed: () => _checkin(o),
            icon: const Icon(Icons.my_location, size: 16),
            label: const Text('到场打卡'),
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              backgroundColor: const Color(0xFF722ED1),
            ),
          ),
        ];
      case OrderStatus.inService:
        return [
          FilledButton.tonal(
            onPressed: () => _openDetail(o),
            style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
            child: const Text('去完工'),
          ),
        ];
      default:
        return [
          TextButton(
            onPressed: () => _openDetail(o),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              foregroundColor: scheme.primary,
            ),
            child: const Text('查看'),
          ),
        ];
    }
  }
}
