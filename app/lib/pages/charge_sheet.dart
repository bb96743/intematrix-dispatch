import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/session.dart';
import '../main.dart';
import '../models/evidence.dart';
import '../models/order.dart';

/// 收费登记：上门费 + 材料费，扫码或现金。
///
/// 材料费由配件核销自动累加到工单上，这里只做确认与补充；
/// 现金要留收款人，扫码走后端收款网关，两者都以 PAID 为完成标志。
Future<bool> showChargeSheet(
  BuildContext context,
  Order order, {
  EvidenceCharge? existing,
}) async {
  final done = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ChargeSheet(order: order, existing: existing),
  );
  return done == true;
}

class ChargeSheet extends StatefulWidget {
  const ChargeSheet({super.key, required this.order, this.existing});

  final Order order;
  final EvidenceCharge? existing;

  @override
  State<ChargeSheet> createState() => _ChargeSheetState();
}

class _ChargeSheetState extends State<ChargeSheet> {
  late final TextEditingController _door = TextEditingController(
    text: moneyPlain(widget.existing?.doorFee ?? widget.order.doorFee),
  );
  late final TextEditingController _material = TextEditingController(
    text: moneyPlain(widget.existing?.materialFee ?? widget.order.materialFee),
  );
  late final TextEditingController _receiver =
      TextEditingController(text: widget.existing?.cashReceiver.isNotEmpty == true
          ? widget.existing!.cashReceiver
          : Session.realName);
  late final TextEditingController _remark =
      TextEditingController(text: widget.existing?.remark ?? '');

  late String _method = widget.existing?.payMethod.isNotEmpty == true
      ? widget.existing!.payMethod
      : 'CASH';

  bool _busy = false;
  String? _error;

  bool get _locked => widget.existing?.paid == true;

  /// 材料费是不是配件核销堆出来的——是的话不让手改，避免和库存账不一致
  bool get _materialLocked => widget.order.materialFee > 0;

  double get _doorValue => double.tryParse(_door.text.trim()) ?? 0;

  double get _materialValue => double.tryParse(_material.text.trim()) ?? 0;

  double get _total => _doorValue + _materialValue;

  @override
  void dispose() {
    _door.dispose();
    _material.dispose();
    _receiver.dispose();
    _remark.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || _locked) {
      return;
    }
    if (_doorValue < 0 || _materialValue < 0) {
      setState(() => _error = '费用不能为负数');
      return;
    }
    if (_method == 'CASH' && _receiver.text.trim().isEmpty) {
      setState(() => _error = '现金收款请填写收款人');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final data = await guard(() => Api.post(
            '/api/app/orders/${widget.order.id}/charges',
            body: {
              'doorFee': _doorValue,
              'materialFee': _materialValue,
              'payMethod': _method,
              if (_method == 'CASH') 'cashReceiver': _receiver.text.trim(),
              if (_remark.text.trim().isNotEmpty) 'remark': _remark.text.trim(),
            },
          ));
      if (!mounted) {
        return;
      }
      final charge = data is Map<String, dynamic> ? EvidenceCharge.fromJson(data) : null;
      Navigator.of(context).pop(true);
      // 扫码未完成支付时要提醒，不能让师傅以为款已到账
      if (charge != null && !charge.paid) {
        toast(context, '收款已登记但尚未支付成功，请引导客户重新支付', error: true);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFFF4F6F9),
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD8DEE8),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Text('收费登记',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 8),
                    Text(widget.order.orderNo,
                        style: const TextStyle(
                            fontSize: 11.5, color: Color(0xFF8A94A6), fontFamily: 'monospace')),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                  ],
                ),
                if (_locked)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF7EF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.verified_outlined, size: 16, color: Color(0xFF0F7B4F)),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            '该工单已收款 ${money(widget.existing?.totalFee)}，如需修改请联系客服',
                            style: const TextStyle(fontSize: 12, color: Color(0xFF0F7B4F)),
                          ),
                        ),
                      ],
                    ),
                  ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _moneyField(
                          label: '上门费',
                          controller: _door,
                          hint: '0.00',
                        ),
                        const SizedBox(height: 14),
                        _moneyField(
                          label: '材料费',
                          controller: _material,
                          hint: '0.00',
                          readOnly: _materialLocked,
                          hintText: _materialLocked ? '已按配件核销自动累计' : null,
                        ),
                        if (!_materialLocked) ...[
                          const SizedBox(height: 6),
                          const Text(
                            '没有从仓库领料的工单，材料费可手工填写；领过料的会自动累计，不可改。',
                            style: TextStyle(fontSize: 11, color: Color(0xFF8A94A6), height: 1.45),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF7F8FA),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              const Text('应收合计',
                                  style: TextStyle(fontSize: 12.5, color: Color(0xFF5A6472))),
                              const Spacer(),
                              Text(
                                money(_total),
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF23303F),
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('收款方式',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            _methodTile('CASH', '现金收款', '当面点清后确认', Icons.payments_outlined),
                            const SizedBox(width: 10),
                            _methodTile('SCAN', '扫码收款', '调起收款网关', Icons.qr_code_2),
                          ],
                        ),
                        if (_method == 'CASH') ...[
                          const SizedBox(height: 12),
                          const Text('收款人',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _receiver,
                            enabled: !_locked,
                            decoration: const InputDecoration(hintText: '实际收款的师傅姓名'),
                          ),
                        ],
                        const SizedBox(height: 12),
                        const Text('备注',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _remark,
                          enabled: !_locked,
                          maxLines: 2,
                          decoration: const InputDecoration(hintText: '如：客户另付打孔费 20 元'),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!, style: TextStyle(fontSize: 12, color: scheme.error)),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _locked || _busy ? null : _submit,
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                    child: Text(_locked ? '已收款' : (_busy ? '提交中…' : '确认收款 ${money(_total)}')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _moneyField({
    required String label,
    required TextEditingController controller,
    required String hint,
    bool readOnly = false,
    String? hintText,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
            const Spacer(),
            if (hintText != null)
              Text(hintText, style: const TextStyle(fontSize: 11, color: Color(0xFF8A94A6))),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          readOnly: readOnly || _locked,
          enabled: !_locked,
          onChanged: (_) => setState(() {}),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            hintText: hint,
            prefixText: '¥ ',
            filled: true,
            fillColor: readOnly ? const Color(0xFFF2F4F7) : const Color(0xFFF7F8FA),
          ),
        ),
      ],
    );
  }

  Widget _methodTile(String value, String title, String subtitle, IconData icon) {
    final selected = _method == value;
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: GestureDetector(
        onTap: _locked ? null : () => setState(() => _method = value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
          decoration: BoxDecoration(
            color: selected ? scheme.primary.withValues(alpha: 0.06) : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? scheme.primary : const Color(0xFFE3E8EF),
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: selected ? scheme.primary : const Color(0xFF8A94A6)),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        color: selected ? scheme.primary : const Color(0xFF23303F),
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10.5, color: Color(0xFF8A94A6)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
