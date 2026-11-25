import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../main.dart';
import '../models/part.dart';
import '../models/part_doc.dart';
import 'part_checkout_sheet.dart';

/// 三种单据共用一条领料入口：领用出库、核销归集、退库回仓。
enum PartDocKind {
  pick('PICK', '领用', '提交后由客服审核，通过即从仓库出库'),
  writeOff('WRITE_OFF', '核销', '现场用掉的料挂到工单，审核后计入材料费'),
  returnBack('RETURN', '退库', '没用完的料退回仓库，审核后库存加回');

  const PartDocKind(this.code, this.label, this.hint);

  final String code;
  final String label;
  final String hint;

  IconData get icon => switch (this) {
        PartDocKind.pick => Icons.outbox_outlined,
        PartDocKind.writeOff => Icons.receipt_long_outlined,
        PartDocKind.returnBack => Icons.assignment_return_outlined,
      };

  Color get color => switch (this) {
        PartDocKind.pick => const Color(0xFF1677FF),
        PartDocKind.writeOff => const Color(0xFFD46B08),
        PartDocKind.returnBack => const Color(0xFF389E0D),
      };

  /// 领用看仓库库存，核销/退库看师傅手上还有多少
  String get limitLabel => this == PartDocKind.pick ? '库存' : '在手';
}

class PartsPage extends StatefulWidget {
  const PartsPage({super.key, required this.onOpenDocs});

  final VoidCallback onOpenDocs;

  @override
  State<PartsPage> createState() => _PartsPageState();
}

class _PartsPageState extends State<PartsPage> {
  final TextEditingController _search = TextEditingController();
  Timer? _debounce;

  PartDocKind _kind = PartDocKind.pick;
  String _category = '全部';
  String _keyword = '';

  List<Part> _parts = [];
  bool _loading = true;
  String? _error;

  /// partId -> 数量
  final Map<String, int> _cart = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final data = await guard(() => Api.get('/api/app/parts', query: {'keyword': _keyword}));
      final list = (data as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Part.fromJson)
          .toList();
      if (!mounted) {
        return;
      }
      setState(() {
        _parts = list;
        _loading = false;
        _error = null;
      });
      _pruneCart();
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

  void _pruneCart() {
    final byId = {for (final p in _parts) p.id: p};
    _cart.removeWhere((id, qty) {
      final p = byId[id];
      return p == null || _maxFor(p) <= 0;
    });
    _cart.updateAll((id, qty) {
      final p = byId[id];
      if (p == null) {
        return qty;
      }
      final max = _maxFor(p);
      return qty > max ? max : qty;
    });
    setState(() {});
  }

  int _maxFor(Part p) => _kind == PartDocKind.pick ? p.stock : p.onHand;

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _keyword = value.trim();
      _load();
    });
  }

  void _switchKind(PartDocKind kind) {
    if (kind == _kind) {
      return;
    }
    setState(() {
      _kind = kind;
      _cart.clear();
    });
  }

  void _add(Part p) {
    final max = _maxFor(p);
    if (max <= 0) {
      toast(
        context,
        _kind == PartDocKind.pick ? '仓库暂无库存' : '手上没有可${_kind.label}的「${p.partName}」',
        error: true,
      );
      return;
    }
    final cur = _cart[p.id] ?? 0;
    if (cur >= max) {
      toast(context, '最多 ${_kind.label} $max ${p.unit}', error: true);
      return;
    }
    setState(() => _cart[p.id] = cur + 1);
  }

  void _minus(Part p) {
    setState(() {
      final cur = _cart[p.id] ?? 0;
      if (cur <= 1) {
        _cart.remove(p.id);
      } else {
        _cart[p.id] = cur - 1;
      }
    });
  }

  List<Part> get _selectedParts => _parts.where((p) => (_cart[p.id] ?? 0) > 0).toList();

  double get _cartAmount => _selectedParts.fold(
        0,
        (sum, p) => sum + p.price * (_cart[p.id] ?? 0),
      );

  int get _cartQty => _cart.values.fold(0, (s, v) => s + v);

  Future<void> _checkout() async {
    final selected = _selectedParts;
    if (selected.isEmpty) {
      return;
    }
    final doc = await showModalBottomSheet<PartDoc>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => PartCheckoutSheet(
        kind: _kind,
        parts: selected,
        quantities: Map<String, int>.from(_cart),
      ),
    );
    if (doc == null || !mounted) {
      return;
    }
    setState(() => _cart.clear());
    await _showSuccess(doc);
    await _load(silent: true);
  }

  Future<void> _showSuccess(PartDoc doc) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.check_circle, color: Color(0xFF389E0D), size: 40),
        title: const Text('已提交，等待客服审核'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('单号：${doc.docNo}', style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text('${doc.docTypeLabel} · ${doc.summary} · ${money(doc.totalAmount)}'),
            const SizedBox(height: 8),
            Text(
              doc.docType == 'PICK' ? '审核通过后仓库自动扣减库存。' : '审核通过后自动处理库存与工单材料费。',
              style: TextStyle(fontSize: 13, color: Theme.of(ctx).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('继续领料'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.onOpenDocs();
            },
            child: const Text('查看单据'),
          ),
        ],
      ),
    );
  }

  List<String> get _categories {
    final set = <String>{};
    for (final p in _parts) {
      if (p.category.isNotEmpty) {
        set.add(p.category);
      }
    }
    final list = set.toList()..sort();
    return ['全部', ...list];
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('配件领用'),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: () => _load(silent: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          _kindSwitch(scheme),
          _hintBar(scheme),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: '搜索配件名称或编码',
                prefixIcon: const Icon(Icons.search, size: 20),
                isDense: true,
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          _search.clear();
                          _keyword = '';
                          _load();
                          setState(() {});
                        },
                      ),
              ),
            ),
          ),
          if (_categories.length > 1) _categoryBar(scheme),
          Expanded(child: _body(scheme)),
        ],
      ),
      bottomNavigationBar: _cartBar(scheme),
    );
  }

  Widget _kindSwitch(ColorScheme scheme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Row(
        children: PartDocKind.values.map((k) {
          final active = k == _kind;
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: k == PartDocKind.returnBack ? 0 : 8),
              child: InkWell(
                onTap: () => _switchKind(k),
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: active ? k.color : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: active ? k.color : const Color(0xFFE6E8EC)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(k.icon, size: 17, color: active ? Colors.white : const Color(0xFF5A6472)),
                      const SizedBox(width: 6),
                      Text(
                        k.label,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                          color: active ? Colors.white : const Color(0xFF5A6472),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _hintBar(ColorScheme scheme) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: _kind.color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 16, color: _kind.color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _kind.hint,
              style: TextStyle(fontSize: 12.5, color: _kind.color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryBar(ColorScheme scheme) {
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: _categories.map((c) {
          final active = c == _category;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(c),
              selected: active,
              showCheckmark: false,
              labelStyle: TextStyle(
                fontSize: 13,
                color: active ? scheme.primary : const Color(0xFF5A6472),
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              ),
              onSelected: (_) => setState(() => _category = c),
            ),
          );
        }).toList(),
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
              FilledButton.tonal(onPressed: _load, child: const Text('重试')),
            ],
          ),
        ),
      );
    }
    final list = _parts.where((p) => _category == '全部' || p.category == _category).toList();
    if (list.isEmpty) {
      return Center(
        child: Text('没有匹配的配件', style: TextStyle(color: scheme.onSurfaceVariant)),
      );
    }
    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) => _partCard(list[i], scheme),
      ),
    );
  }

  Widget _partCard(Part p, ColorScheme scheme) {
    final qty = _cart[p.id] ?? 0;
    final max = _maxFor(p);
    final disabled = max <= 0;
    return Opacity(
      opacity: disabled ? 0.55 : 1,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F5FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.hardware_outlined, size: 22, color: scheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            p.partName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (p.lowStock) ...[
                          const SizedBox(width: 6),
                          _tag('库存紧张', const Color(0xFFD46B08)),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${p.partCode}${p.category.isEmpty ? '' : ' · ${p.category}'}',
                      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          money(p.price),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: scheme.primary,
                          ),
                        ),
                        Text(
                          ' / ${p.unit}',
                          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                        ),
                        const Spacer(),
                        Text(
                          _kind == PartDocKind.pick ? '库存 ${p.stock}${p.unit}' : '在手 ${p.onHand}${p.unit}',
                          style: TextStyle(
                            fontSize: 12,
                            color: disabled ? scheme.error : const Color(0xFF5A6472),
                          ),
                        ),
                      ],
                    ),
                    if (_kind != PartDocKind.pick && p.onHand > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        '仓库 ${p.stock}${p.unit} · 已领未核销 ${p.onHand}${p.unit}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              _qtyControl(p, qty, max),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text, style: TextStyle(fontSize: 10.5, color: color, height: 1.3)),
    );
  }

  Widget _qtyControl(Part p, int qty, int max) {
    if (qty == 0) {
      return SizedBox(
        height: 34,
        child: FilledButton.tonalIcon(
          onPressed: max <= 0 ? null : () => _add(p),
          icon: const Icon(Icons.add, size: 16),
          label: Text(max <= 0 ? '不可${_kind.label}' : '加入'),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            textStyle: const TextStyle(fontSize: 13),
          ),
        ),
      );
    }
    return Container(
      height: 34,
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFDCE0E6)),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(17),
            onTap: () => _minus(p),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              child: Icon(Icons.remove, size: 17),
            ),
          ),
          SizedBox(
            width: 22,
            child: Text(
              '$qty',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(17),
            onTap: () => _add(p),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              child: Icon(Icons.add, size: 17, color: qty >= max ? const Color(0xFFB9BFC8) : null),
            ),
          ),
        ],
      ),
    );
  }

  Widget? _cartBar(ColorScheme scheme) {
    if (_cart.isEmpty) {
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
        child: Row(
          children: [
            Badge(
              label: Text('$_cartQty'),
              child: Icon(Icons.shopping_cart_outlined, color: scheme.primary, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                // 底部栏给的是松约束，Column 默认 max 会把整条栏撑到全屏
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '已选 ${_selectedParts.length} 项 · $_cartQty 件',
                    style: const TextStyle(fontSize: 13, color: Color(0xFF5A6472)),
                  ),
                  Text(
                    money(_cartAmount),
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: scheme.primary),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 42,
              child: FilledButton(
                onPressed: _checkout,
                style: FilledButton.styleFrom(
                  backgroundColor: _kind.color,
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                ),
                child: Text('提交${_kind.label}单'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
