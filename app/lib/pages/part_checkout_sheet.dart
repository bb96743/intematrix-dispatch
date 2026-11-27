import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../main.dart';
import '../models/part.dart';
import '../models/part_doc.dart';
import 'parts_page.dart';

/// 确认页：核对明细、核销挂单、填备注，提交后回到列表。
class PartCheckoutSheet extends StatefulWidget {
  const PartCheckoutSheet({
    super.key,
    required this.kind,
    required this.parts,
    required this.quantities,
  });

  final PartDocKind kind;
  final List<Part> parts;
  final Map<String, int> quantities;

  @override
  State<PartCheckoutSheet> createState() => _PartCheckoutSheetState();
}

class _PartCheckoutSheetState extends State<PartCheckoutSheet> {
  final TextEditingController _remark = TextEditingController();

  List<MyOrder> _orders = [];
  bool _loadingOrders = false;
  String? _orderId;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.kind == PartDocKind.writeOff) {
      _loadOrders();
    }
  }

  @override
  void dispose() {
    _remark.dispose();
    super.dispose();
  }

  Future<void> _loadOrders() async {
    setState(() => _loadingOrders = true);
    try {
      final data = await guard(() => Api.get('/api/app/orders/mine'));
      final list = (data as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(MyOrder.fromJson)
          .where((o) => o.status != 'FINISHED' && o.status != 'CANCELLED')
          .toList();
      if (!mounted) {
        return;
      }
      setState(() {
        _orders = list;
        _loadingOrders = false;
        if (list.length == 1) {
          _orderId = list.first.id;
        }
      });
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _loadingOrders = false);
      toast(context, e.message, error: true);
    }
  }

  double get _total => widget.parts.fold(
        0,
        (sum, p) => sum + p.price * (widget.quantities[p.id] ?? 0),
      );

  int get _totalQty => widget.parts.fold(0, (s, p) => s + (widget.quantities[p.id] ?? 0));

  Future<void> _submit() async {
    if (_submitting) {
      return;
    }
    if (widget.kind == PartDocKind.writeOff && (_orderId == null || _orderId!.isEmpty)) {
      toast(context, '核销必须选择关联工单', error: true);
      return;
    }
    setState(() => _submitting = true);
    try {
      final body = <String, dynamic>{
        'docType': widget.kind.code,
        if (widget.kind == PartDocKind.writeOff) 'orderId': _orderId,
        if (_remark.text.trim().isNotEmpty) 'remark': _remark.text.trim(),
        'items': widget.parts
            .map((p) => {'partId': p.id, 'qty': widget.quantities[p.id] ?? 0})
            .toList(),
      };
      final data = await guard(() => Api.post('/api/app/part-docs', body: body));
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(PartDoc.fromJson(data as Map<String, dynamic>));
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _submitting = false);
      toast(context, e.message, error: true);
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _submitting = false);
      toast(context, '提交失败：$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final kind = widget.kind;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.86),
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
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: kind.color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      children: [
                        Icon(kind.icon, size: 14, color: kind.color),
                        const SizedBox(width: 4),
                        Text(
                          '${kind.label}单',
                          style: TextStyle(fontSize: 12, color: kind.color, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 20),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (kind == PartDocKind.writeOff) ...[
                      _orderPicker(scheme),
                      const SizedBox(height: 16),
                    ],
                    _sectionTitle('配件明细', '$_totalQty 件'),
                    const SizedBox(height: 8),
                    ...widget.parts.map((p) => _itemRow(p, scheme)),
                    const SizedBox(height: 16),
                    _sectionTitle('备注', '选填'),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _remark,
                      maxLines: 2,
                      maxLength: 100,
                      decoration: const InputDecoration(
                        hintText: '例如：3 号楼 2 单元热水器安装，用掉生料带 2 卷',
                        counterText: '',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFEDEFF3))),
              ),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('合计', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                      Text(
                        money(_total),
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: kind.color),
                      ),
                    ],
                  ),
                  const Spacer(),
                  SizedBox(
                    height: 46,
                    child: FilledButton(
                      onPressed: _submitting ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: kind.color,
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                      ),
                      child: _submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Text('提交${kind.label}单'),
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

  Widget _sectionTitle(String title, String trailing) {
    return Row(
      children: [
        Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(width: 8),
        Text(
          trailing,
          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _orderPicker(ColorScheme scheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('关联工单', '核销必填'),
        const SizedBox(height: 8),
        if (_loadingOrders)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: LinearProgressIndicator(minHeight: 2),
          )
        else if (_orders.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7E6),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text(
              '没有可挂的工单。核销要把材料费记到工单上，只有本人已接单的工单才能核销，请先接单或联系客服派单。',
              style: TextStyle(fontSize: 12.5, color: Color(0xFFAD6800)),
            ),
          )
        else
          DropdownButtonFormField<String>(
            initialValue: _orderId,
            isExpanded: true,
            decoration: const InputDecoration(
              hintText: '选择本次上门对应的工单',
              prefixIcon: Icon(Icons.assignment_outlined, size: 20),
            ),
            items: _orders
                .map((o) => DropdownMenuItem(
                      value: o.id,
                      child: Text(
                        '${o.orderNo} · ${o.customerName} · ${o.statusLabel}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13.5),
                      ),
                    ))
                .toList(),
            onChanged: (v) => setState(() => _orderId = v),
          ),
      ],
    );
  }

  Widget _itemRow(Part p, ColorScheme scheme) {
    final qty = widget.quantities[p.id] ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.partName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(
                  '${p.partCode} · ${money(p.price)}/${p.unit} · ${widget.kind.limitLabel} ${widget.kind == PartDocKind.pick ? p.stock : p.onHand}',
                  style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Text('× $qty', style: const TextStyle(fontSize: 13, color: Color(0xFF5A6472))),
          const SizedBox(width: 14),
          SizedBox(
            width: 68,
            child: Text(
              money(p.price * qty),
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
