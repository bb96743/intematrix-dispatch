/// 金额与时间的小工具。后端时间形如 `2026-11-25T14:03:22`。
String money(num? v) => '¥${(v ?? 0).toStringAsFixed(2)}';

String moneyPlain(num? v) => (v ?? 0).toStringAsFixed(2);

String fmtDateTime(String? iso, {bool withTime = true}) {
  if (iso == null || iso.isEmpty) {
    return '—';
  }
  final t = iso.replaceFirst('T', ' ');
  if (t.length < 16) {
    return t;
  }
  return withTime ? t.substring(0, 16) : t.substring(0, 10);
}

/// 相对时间，列表里更好读
String relativeTime(String? iso) {
  if (iso == null || iso.isEmpty) {
    return '';
  }
  final dt = DateTime.tryParse(iso);
  if (dt == null) {
    return fmtDateTime(iso);
  }
  final diff = DateTime.now().difference(dt);
  if (diff.inMinutes < 1) {
    return '刚刚';
  }
  if (diff.inMinutes < 60) {
    return '${diff.inMinutes} 分钟前';
  }
  if (diff.inHours < 24) {
    return '${diff.inHours} 小时前';
  }
  if (diff.inDays < 7) {
    return '${diff.inDays} 天前';
  }
  return fmtDateTime(iso, withTime: false);
}
