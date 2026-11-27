import '../core/api.dart';

/// 结算明细：一单一行，金额、规则、申诉痕迹都在这里。
/// 后端 `rate` 是小数（0.3000 表示 30%），展示时再转百分比。
class SettlementItem {
  SettlementItem({
    required this.id,
    required this.orderNo,
    required this.projectType,
    required this.finishedAt,
    required this.ruleName,
    required this.baseAmount,
    required this.rate,
    required this.commissionAmount,
    required this.disputeStatus,
    required this.disputeReason,
    required this.originalAmount,
    required this.adjustedAmount,
    required this.adjustRemark,
    required this.adjustAt,
  });

  final String id;
  final String orderNo;
  final String projectType;
  final String finishedAt;
  final String ruleName;
  final double baseAmount;
  final double rate;
  final double commissionAmount;
  final String disputeStatus;
  final String disputeReason;
  final double? originalAmount;
  final double? adjustedAmount;
  final String adjustRemark;
  final String adjustAt;

  factory SettlementItem.fromJson(Map<String, dynamic> j) => SettlementItem(
        id: Api.asId(j['id']),
        orderNo: asText(j['orderNo']),
        projectType: asText(j['projectType']),
        finishedAt: asText(j['finishedAt']),
        ruleName: asText(j['ruleName']),
        baseAmount: asDouble(j['baseAmount']),
        rate: asDouble(j['rate']),
        commissionAmount: asDouble(j['commissionAmount']),
        disputeStatus: asText(j['disputeStatus']).isEmpty ? 'NONE' : asText(j['disputeStatus']),
        disputeReason: asText(j['disputeReason']),
        originalAmount: j['originalAmount'] == null ? null : asDouble(j['originalAmount']),
        adjustedAmount: j['adjustedAmount'] == null ? null : asDouble(j['adjustedAmount']),
        adjustRemark: asText(j['adjustRemark']),
        adjustAt: asText(j['adjustAt']),
      );

  bool get pending => disputeStatus == 'PENDING';

  bool get adjusted => disputeStatus == 'ADJUSTED';

  bool get rejected => disputeStatus == 'REJECTED';

  /// NONE 才能提申诉，PENDING/ADJUSTED/REJECTED 都走线下沟通
  bool get disputable => disputeStatus == 'NONE';

  String get disputeLabel => switch (disputeStatus) {
        'PENDING' => '申诉待处理',
        'ADJUSTED' => '已调整',
        'REJECTED' => '已驳回',
        _ => '',
      };

  /// 30%（rate=0.3）或「固定 10 元」（rate=0）
  String get rateLabel {
    if (rate <= 0) {
      return ruleName.isEmpty ? '固定金额' : ruleName;
    }
    // 0.3 * 100 在浮点里是 30.000000000000004，先按千分位取整再决定小数位
    final pct = (rate * 1000).round() / 10;
    final text = pct == pct.roundToDouble() ? pct.toStringAsFixed(0) : pct.toStringAsFixed(1);
    return '$text%';
  }
}

/// 一个月一张结算单，`status` 为 CONFIRMED 后金额锁定。
class Settlement {
  Settlement({
    required this.id,
    required this.month,
    required this.orderCount,
    required this.totalAmount,
    required this.commissionAmount,
    required this.disputeCount,
    required this.status,
    required this.generatedAt,
    required this.updatedAt,
    required this.items,
  });

  final String id;
  final String month;
  final int orderCount;
  final double totalAmount;
  final double commissionAmount;
  final int disputeCount;
  final String status;
  final String generatedAt;
  final String updatedAt;
  final List<SettlementItem> items;

  factory Settlement.fromJson(Map<String, dynamic> j) {
    final s = j['settlement'];
    final meta = s is Map<String, dynamic> ? s : const <String, dynamic>{};
    return Settlement(
      id: Api.asId(meta['id']),
      month: asText(meta['settleMonth']),
      orderCount: asInt(meta['orderCount']),
      totalAmount: asDouble(meta['totalAmount']),
      commissionAmount: asDouble(meta['commissionAmount']),
      disputeCount: asInt(meta['disputeCount']),
      status: asText(meta['status']).isEmpty ? 'DRAFT' : asText(meta['status']),
      generatedAt: asText(meta['generatedAt']),
      updatedAt: asText(meta['updatedAt']),
      items: (j['items'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(SettlementItem.fromJson)
          .toList(),
    );
  }

  bool get confirmed => status == 'CONFIRMED';

  String get statusLabel => confirmed ? '已确认' : '待确认';

  /// 「2026-11」→「2026 年 11 月」
  String get monthLabel {
    final parts = month.split('-');
    if (parts.length != 2) {
      return month;
    }
    return '${parts[0]} 年 ${int.tryParse(parts[1]) ?? parts[1]} 月';
  }

  int get pendingCount => items.where((i) => i.pending).length;
}
