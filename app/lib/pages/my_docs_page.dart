import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../main.dart';
import '../models/part_doc.dart';

class MyDocsPage extends StatefulWidget {
  const MyDocsPage({super.key});

  @override
  State<MyDocsPage> createState() => MyDocsPageState();
}

class MyDocsPageState extends State<MyDocsPage> {
  static const _filters = ['全部', '待审核', '已通过', '已驳回'];

  List<PartDoc> _docs = [];
  bool _loading = true;
  String? _error;
  String _filter = '全部';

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
      _loading = _docs.isEmpty;
      _error = null;
    });
    try {
      final data = await guard(() => Api.get('/api/app/part-docs/mine', query: {'limit': 100}));
      final list = (data as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(PartDoc.fromJson)
          .toList();
      if (!mounted) {
        return;
      }
      setState(() {
        _docs = list;
        _loading = false;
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

  List<PartDoc> get _visible {
    return switch (_filter) {
      '待审核' => _docs.where((d) => d.pending).toList(),
      '已通过' => _docs.where((d) => d.approved).toList(),
      '已驳回' => _docs.where((d) => d.rejected).toList(),
      _ => _docs,
    };
  }

  int _countOf(String f) => switch (f) {
        '待审核' => _docs.where((d) => d.pending).length,
        '已通过' => _docs.where((d) => d.approved).length,
        '已驳回' => _docs.where((d) => d.rejected).length,
        _ => _docs.length,
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的配件单据'),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: _filters.map((f) {
                final active = f == _filter;
                final count = _countOf(f);
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(count > 0 ? '$f $count' : f),
                    selected: active,
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                      color: active ? scheme.primary : const Color(0xFF5A6472),
                    ),
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                );
              }).toList(),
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
    final list = _visible;
    if (list.isEmpty) {
      return RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          children: [
            SizedBox(height: MediaQuery.sizeOf(context).height * 0.2),
            Icon(Icons.receipt_long_outlined, size: 48, color: scheme.outlineVariant),
            const SizedBox(height: 12),
            Center(
              child: Text(
                _filter == '全部' ? '还没有提交过配件单据' : '没有$_filter的单据',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: reload,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) => _docCard(list[i], scheme),
      ),
    );
  }

  Widget _docCard(PartDoc d, ColorScheme scheme) {
    final color = _typeColor(d.docType);
    final (statusColor, statusBg) = _statusColors(d);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openDetail(d),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(_typeIcon(d.docType), size: 18, color: color),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d.docNo,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${d.docTypeLabel} · ${relativeTime(d.createdAt)}',
                          style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: statusBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      d.statusLabel,
                      style: TextStyle(fontSize: 11.5, color: statusColor, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      d.summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: Color(0xFF3D4756)),
                    ),
                  ),
                  Text(
                    money(d.totalAmount),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              if (d.orderNo.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.link, size: 13, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Text(
                      '${d.orderNo}${d.customerName.isEmpty ? '' : ' · ${d.customerName}'}',
                      style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ],
              if (d.rejected && d.auditRemark.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1F0),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '驳回原因：${d.auditRemark}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFFCF1322)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Color _typeColor(String type) => switch (type) {
        'PICK' => const Color(0xFF1677FF),
        'WRITE_OFF' => const Color(0xFFD46B08),
        'RETURN' => const Color(0xFF389E0D),
        _ => const Color(0xFF5A6472),
      };

  IconData _typeIcon(String type) => switch (type) {
        'PICK' => Icons.outbox_outlined,
        'WRITE_OFF' => Icons.receipt_long_outlined,
        'RETURN' => Icons.assignment_return_outlined,
        _ => Icons.description_outlined,
      };

  (Color, Color) _statusColors(PartDoc d) {
    if (d.approved) {
      return (const Color(0xFF389E0D), const Color(0xFFF0FBEC));
    }
    if (d.rejected) {
      return (const Color(0xFFCF1322), const Color(0xFFFFF1F0));
    }
    return (const Color(0xFFD46B08), const Color(0xFFFFF7E6));
  }

  Future<void> _openDetail(PartDoc d) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _DocDetailSheet(doc: d),
    );
  }
}

class _DocDetailSheet extends StatelessWidget {
  const _DocDetailSheet({required this.doc});

  final PartDoc doc;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFFE0E3E8),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(doc.docNo, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(
                        '${doc.docTypeLabel} · 提交于 ${doc.createdLabel}',
                        style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _statusBanner(scheme),
                  const SizedBox(height: 16),
                  const Text('配件明细', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  ...doc.items.map((it) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${it.partName}  × ${it.qty}${it.unit}',
                                style: const TextStyle(fontSize: 13.5),
                              ),
                            ),
                            Text(
                              money(it.amount),
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      )),
                  const Divider(height: 24),
                  Row(
                    children: [
                      const Text('合计金额', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                      const Spacer(),
                      Text(
                        money(doc.totalAmount),
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (doc.orderNo.isNotEmpty) _meta(context, '关联工单', '${doc.orderNo}${doc.customerName.isEmpty ? '' : ' · ${doc.customerName}'}'),
                  if (doc.remark.isNotEmpty) _meta(context, '提交备注', doc.remark),
                  if (doc.auditByName.isNotEmpty) _meta(context, '审核人', doc.auditByName),
                  if (doc.auditRemark.isNotEmpty) _meta(context, doc.rejected ? '驳回原因' : '审核意见', doc.auditRemark),
                  const SizedBox(height: 8),
                  Text(
                    doc.pending
                        ? '客服审核通过后自动处理库存与工单材料费，可在本页下拉刷新查看结果。'
                        : doc.approved
                            ? '该单据已审核通过。'
                            : '该单据被驳回，未产生库存变动，可修改后重新提交。',
                    style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant, height: 1.5),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusBanner(ColorScheme scheme) {
    final (color, bg, icon, text) = doc.approved
        ? (
            const Color(0xFF389E0D),
            const Color(0xFFF0FBEC),
            Icons.check_circle_outline,
            '已通过审核，库存与材料费已处理',
          )
        : doc.rejected
            ? (
                const Color(0xFFCF1322),
                const Color(0xFFFFF1F0),
                Icons.cancel_outlined,
                '已驳回，未产生库存变动',
              )
            : (
                const Color(0xFFD46B08),
                const Color(0xFFFFF7E6),
                Icons.hourglass_empty,
                '等待客服审核',
              );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(fontSize: 12.5, color: color))),
        ],
      ),
    );
  }

  Widget _meta(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 12.5, height: 1.45)),
          ),
        ],
      ),
    );
  }
}
