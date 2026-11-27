import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../main.dart';
import '../models/settlement.dart';

/// 我的收入：按月看结算单，逐单核对提成，有异议当场提申诉。
///
/// 师傅最关心两件事——「这个月能拿多少」和「为什么这一单只有这么点」，
/// 所以首屏给应发合计与状态，下面直接铺开逐单明细（基数 / 费率 / 规则）。
class IncomePage extends StatefulWidget {
  const IncomePage({super.key});

  @override
  State<IncomePage> createState() => IncomePageState();
}

class IncomePageState extends State<IncomePage> {
  List<Settlement> _list = [];
  bool _loading = true;
  String? _error;
  String? _month;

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
      _loading = _list.isEmpty;
      _error = null;
    });
    try {
      final data = await guard(() => Api.get('/api/app/settlements'));
      final list = (data as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Settlement.fromJson)
          .toList();
      if (!mounted) {
        return;
      }
      setState(() {
        _list = list;
        _loading = false;
        if (list.isEmpty) {
          _month = null;
        } else if (_month == null || !list.any((s) => s.month == _month)) {
          _month = list.first.month;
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

  Settlement? get _current {
    if (_list.isEmpty) {
      return null;
    }
    return _list.firstWhere((s) => s.month == _month, orElse: () => _list.first);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的收入'),
        actions: [
          IconButton(tooltip: '刷新', onPressed: reload, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _body(scheme),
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
              Icon(Icons.cloud_off, size: 44, color: scheme.outline),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 16),
              FilledButton.tonal(onPressed: reload, child: const Text('重试')),
            ],
          ),
        ),
      );
    }
    final current = _current;
    if (current == null) {
      return RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          children: [
            SizedBox(height: MediaQuery.sizeOf(context).height * 0.18),
            Icon(Icons.savings_outlined, size: 48, color: scheme.outlineVariant),
            const SizedBox(height: 12),
            const Center(
              child: Text('还没有结算单', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                '客服会在次月初生成本月结算单，确认后金额生效。完工并留证齐全的工单才会进提成。',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, height: 1.6, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: reload,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          if (_list.length > 1) ...[
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _list.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final s = _list[i];
                  final active = s.month == current.month;
                  return ChoiceChip(
                    label: Text(s.month),
                    selected: active,
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                      color: active ? scheme.primary : const Color(0xFF5A6472),
                    ),
                    onSelected: (_) => setState(() => _month = s.month),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
          ],
          _summaryCard(current),
          const SizedBox(height: 18),
          Row(
            children: [
              const Text('逐单明细', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(width: 6),
              Text(
                '${current.items.length} 单',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
              const Spacer(),
              if (current.confirmed)
                Text('金额已锁定', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
            ],
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < current.items.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: 14, endIndent: 14),
                  _itemRow(current, current.items[i]),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            '提成 = 计费基数 × 规则费率，基数含上门费与材料费；逐单取整到分后再合计，因此明细相加与合计一致。'
            '对金额有异议点「有异议」提交，客服核实后调整并同步到本页。',
            style: TextStyle(fontSize: 11.5, height: 1.6, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _summaryCard(Settlement s) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: s.confirmed
              ? const [Color(0xFF17663A), Color(0xFF2E9E63)]
              : const [Color(0xFF1257C4), Color(0xFF3A8BFF)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${s.monthLabel}应发提成',
                  style: const TextStyle(fontSize: 12.5, color: Color(0xE6FFFFFF)),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      s.confirmed ? Icons.lock_outline : Icons.hourglass_empty,
                      size: 12,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      s.statusLabel,
                      style: const TextStyle(fontSize: 11.5, color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            money(s.commissionAmount),
            style: const TextStyle(fontSize: 34, height: 1.1, color: Colors.white, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _heroMeta('工单', '${s.orderCount} 单'),
              const SizedBox(width: 18),
              _heroMeta('工单额', money(s.totalAmount)),
              const SizedBox(width: 18),
              _heroMeta('待处理申诉', '${s.pendingCount}'),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            s.confirmed
                ? '财务已确认，金额锁定；再有异议请联系客服人工核对。'
                : '客服确认前金额可能因申诉调整，确认后进发放流程。',
            style: TextStyle(fontSize: 11.5, height: 1.5, color: Colors.white.withValues(alpha: 0.82)),
          ),
          if (s.pendingCount > 0) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                '有 ${s.pendingCount} 笔申诉待客服处理，处理完再确认结算',
                style: const TextStyle(fontSize: 11.5, color: Colors.white),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _heroMeta(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 10.5, color: Colors.white.withValues(alpha: 0.75))),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(fontSize: 13, color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _itemRow(Settlement s, SettlementItem item) {
    final scheme = Theme.of(context).colorScheme;
    final (chipColor, chipBg) = switch (item.disputeStatus) {
      'PENDING' => (const Color(0xFFD46B08), const Color(0xFFFFF7E6)),
      'ADJUSTED' => (const Color(0xFF1677FF), const Color(0xFFEAF2FF)),
      'REJECTED' => (const Color(0xFFCF1322), const Color(0xFFFFF1F0)),
      _ => (const Color(0xFF5A6472), const Color(0xFFF2F4F7)),
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.orderNo,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (item.projectType.isNotEmpty) item.projectType,
                        if (item.finishedAt.isNotEmpty) '${fmtDateTime(item.finishedAt, withTime: false)} 完工',
                      ].join(' · '),
                      style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    money(item.commissionAmount),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '基数 ${money(item.baseAmount)} · ${item.rateLabel}',
                    style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ],
          ),
          if (item.originalAmount != null && item.adjustedAmount != null) ...[
            const SizedBox(height: 8),
            Text(
              '原 ${money(item.originalAmount)} → 调 ${money(item.adjustedAmount)}'
              '${item.adjustRemark.isEmpty ? '' : '：${item.adjustRemark}'}',
              style: const TextStyle(fontSize: 11.5, height: 1.45, color: Color(0xFF1677FF)),
            ),
          ],
          if (item.disputeStatus != 'NONE') ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: chipBg, borderRadius: BorderRadius.circular(20)),
                  child: Text(
                    item.disputeLabel,
                    style: TextStyle(fontSize: 11, color: chipColor, fontWeight: FontWeight.w600),
                  ),
                ),
                if (item.disputeReason.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.disputeReason,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ],
            ),
            // 驳回理由由客服填写，师傅要能看到为什么没通过
            if (item.rejected && item.adjustRemark.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                '驳回理由：${item.adjustRemark}',
                style: TextStyle(fontSize: 11.5, height: 1.45, color: scheme.onSurfaceVariant),
              ),
            ],
          ],
          if (item.disputable && !s.confirmed) ...[
            const SizedBox(height: 2),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => _openDispute(s, item),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('有异议', style: TextStyle(fontSize: 12.5)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openDispute(Settlement s, SettlementItem item) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DisputeSheet(s: s, item: item),
    );
    if (ok == true) {
      await reload();
      if (mounted) {
        toast(context, '已提交申诉，客服核实后调整');
      }
    }
  }
}

class _DisputeSheet extends StatefulWidget {
  const _DisputeSheet({required this.s, required this.item});

  final Settlement s;
  final SettlementItem item;

  @override
  State<_DisputeSheet> createState() => _DisputeSheetState();
}

class _DisputeSheetState extends State<_DisputeSheet> {
  final TextEditingController _reason = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final reason = _reason.text.trim();
    if (reason.isEmpty) {
      setState(() => _error = '请填写异议说明，客服要凭这段描述核对工单');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await guard(() => Api.post(
            '/api/app/settlement-items/${widget.item.id}/dispute',
            body: {'reason': reason},
          ));
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final item = widget.item;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0E3E8),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('提申诉', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(
                  '${item.orderNo} · 当前提成 ${money(item.commissionAmount)}（基数 ${money(item.baseAmount)} · ${item.rateLabel}）',
                  style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _reason,
                  maxLines: 4,
                  maxLength: 200,
                  textInputAction: TextInputAction.newline,
                  decoration: const InputDecoration(
                    hintText: '例如：客户另付了 15 元打孔费，工单金额应为 100 元',
                    counterText: '',
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!, style: TextStyle(fontSize: 12.5, color: scheme.error)),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: Text(_busy ? '提交中…' : '提交申诉'),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '申诉会挂在${widget.s.monthLabel}结算单上，客服处理后状态变为「已调整」或「已驳回」。',
                  style: TextStyle(fontSize: 11.5, height: 1.5, color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
