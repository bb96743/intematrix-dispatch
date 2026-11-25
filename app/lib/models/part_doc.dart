import '../core/api.dart';
import '../core/format.dart';

class PartDocItem {
  PartDocItem({
    required this.partId,
    required this.partName,
    required this.unit,
    required this.qty,
    required this.price,
    required this.amount,
    required this.stock,
  });

  final String partId;
  final String partName;
  final String unit;
  final int qty;
  final double price;
  final double amount;
  final int stock;

  factory PartDocItem.fromJson(Map<String, dynamic> j) => PartDocItem(
        partId: Api.asId(j['partId']),
        partName: asText(j['partName']),
        unit: asText(j['unit']),
        qty: asInt(j['qty']),
        price: asDouble(j['price']),
        amount: asDouble(j['amount']),
        stock: asInt(j['stock']),
      );
}

class PartDoc {
  PartDoc({
    required this.id,
    required this.docNo,
    required this.docType,
    required this.docTypeLabel,
    required this.status,
    required this.statusLabel,
    required this.totalAmount,
    required this.orderNo,
    required this.customerName,
    required this.remark,
    required this.auditRemark,
    required this.auditByName,
    required this.createdAt,
    required this.items,
  });

  final String id;
  final String docNo;
  final String docType;
  final String docTypeLabel;
  final String status;
  final String statusLabel;
  final double totalAmount;
  final String orderNo;
  final String customerName;
  final String remark;
  final String auditRemark;
  final String auditByName;
  final String createdAt;
  final List<PartDocItem> items;

  bool get pending => status == 'PENDING';
  bool get approved => status == 'APPROVED';
  bool get rejected => status == 'REJECTED';

  int get totalQty => items.fold(0, (s, e) => s + e.qty);

  String get summary => items.isEmpty
      ? '无明细'
      : items.length == 1
          ? '${items.first.partName} × ${items.first.qty}${items.first.unit}'
          : '${items.first.partName} 等 ${items.length} 项';

  String get createdLabel => fmtDateTime(createdAt);

  factory PartDoc.fromJson(Map<String, dynamic> j) => PartDoc(
        id: Api.asId(j['id']),
        docNo: asText(j['docNo']),
        docType: asText(j['docType']),
        docTypeLabel: asText(j['docTypeLabel']),
        status: asText(j['status']),
        statusLabel: asText(j['statusLabel']),
        totalAmount: asDouble(j['totalAmount']),
        orderNo: asText(j['orderNo']),
        customerName: asText(j['customerName']),
        remark: asText(j['remark']),
        auditRemark: asText(j['auditRemark']),
        auditByName: asText(j['auditByName']),
        createdAt: asText(j['createdAt']),
        items: (j['items'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(PartDocItem.fromJson)
            .toList(),
      );
}

/// 我的工单，核销时用来挂单
class MyOrder {
  MyOrder({
    required this.id,
    required this.orderNo,
    required this.customerName,
    required this.status,
    required this.statusLabel,
    required this.address,
  });

  final String id;
  final String orderNo;
  final String customerName;
  final String status;
  final String statusLabel;
  final String address;

  factory MyOrder.fromJson(Map<String, dynamic> j) => MyOrder(
        id: Api.asId(j['id']),
        orderNo: asText(j['orderNo']),
        customerName: asText(j['customerName']),
        status: asText(j['status']),
        statusLabel: asText(j['statusLabel']),
        address: asText(j['address']),
      );
}
