import '../core/api.dart';
import '../core/format.dart';
import 'evidence.dart';

/// 工单七态主链：待派 → 已派 → 已接单 → 已出发 → 服务中 → 已完成 → 已回访
/// 师傅端只看得到「已派」之后的单。
class OrderStatus {
  static const waitDispatch = 'WAIT_DISPATCH';
  static const dispatched = 'DISPATCHED';
  static const accepted = 'ACCEPTED';
  static const onTheWay = 'ON_THE_WAY';
  static const inService = 'IN_SERVICE';
  static const completed = 'COMPLETED';
  static const revisited = 'REVISITED';
  static const cancelled = 'CANCELLED';
}

/// 完工证据总览，来自 `/api/app/orders/{id}/evidence`。
/// 师傅端拿它显示"还差什么"，不要自己去拼 completable 规则。
class EvidenceSummary {
  EvidenceSummary({
    required this.beforeCount,
    required this.afterCount,
    required this.siteCount,
    required this.hasSignature,
    required this.hasCharge,
    required this.completable,
    required this.missing,
    required this.checkin,
    this.photos = const [],
    this.signature,
    this.charge,
  });

  final int beforeCount;
  final int afterCount;
  final int siteCount;
  final bool hasSignature;
  final bool hasCharge;
  final bool completable;
  final List<String> missing;
  final CheckinResult? checkin;

  /// 完整照片明细，详情页用来渲染缩略图与删除
  final List<EvidencePhoto> photos;
  final EvidenceSignature? signature;
  final EvidenceCharge? charge;

  int get photoCount => beforeCount + afterCount + siteCount;

  List<EvidencePhoto> photosOf(String type) =>
      photos.where((p) => p.photoType == type).toList();

  factory EvidenceSummary.fromJson(Map<String, dynamic> j) {
    final checkin = j['checkin'];
    final signature = j['signature'];
    final charge = j['charge'];
    final photos = <EvidencePhoto>[];
    for (final key in const ['beforePhotos', 'afterPhotos', 'sitePhotos']) {
      final list = j[key];
      if (list is List) {
        photos.addAll(list.whereType<Map<String, dynamic>>().map(EvidencePhoto.fromJson));
      }
    }
    return EvidenceSummary(
      beforeCount: _len(j['beforePhotos']),
      afterCount: _len(j['afterPhotos']),
      siteCount: _len(j['sitePhotos']),
      hasSignature: j['signature'] != null,
      hasCharge: j['charge'] != null,
      completable: j['completable'] == true,
      missing: (j['missing'] is List)
          ? (j['missing'] as List).map((e) => asText(e)).where((e) => e.isNotEmpty).toList()
          : <String>[],
      checkin: checkin is Map<String, dynamic> ? CheckinResult.fromJson(checkin) : null,
      photos: photos,
      signature:
          signature is Map<String, dynamic> ? EvidenceSignature.fromJson(signature) : null,
      charge: charge is Map<String, dynamic> ? EvidenceCharge.fromJson(charge) : null,
    );
  }

  static int _len(dynamic v) => v is List ? v.length : 0;
}

class Order {
  Order({
    required this.id,
    required this.orderNo,
    required this.customerName,
    required this.customerPhone,
    required this.city,
    required this.district,
    required this.address,
    required this.lng,
    required this.lat,
    required this.productType,
    required this.serviceType,
    required this.requireTime,
    required this.remark,
    required this.status,
    required this.statusLabel,
    required this.allowedNext,
    required this.technicianName,
    required this.dispatchCount,
    required this.doorFee,
    required this.materialFee,
    required this.totalFee,
    required this.checkinAbnormal,
    required this.evidenceOk,
    required this.createdAt,
    required this.dispatchedAt,
    required this.acceptedAt,
    required this.departedAt,
    required this.arrivedAt,
    required this.finishedAt,
  });

  final String id;
  final String orderNo;
  final String customerName;
  final String customerPhone;
  final String city;
  final String district;
  final String address;
  final double lng;
  final double lat;
  final String productType;
  final String serviceType;
  final String requireTime;
  final String remark;

  final String status;
  final String statusLabel;
  final Set<String> allowedNext;

  final String technicianName;
  final int dispatchCount;

  final double doorFee;
  final double materialFee;
  final double totalFee;

  final int checkinAbnormal;
  final int evidenceOk;

  final String createdAt;
  final String dispatchedAt;
  final String acceptedAt;
  final String departedAt;
  final String arrivedAt;
  final String finishedAt;

  bool get isPending => status == OrderStatus.dispatched;
  bool get isRunning =>
      status == OrderStatus.accepted ||
      status == OrderStatus.onTheWay ||
      status == OrderStatus.inService;
  bool get isDone => status == OrderStatus.completed || status == OrderStatus.revisited;

  /// 完整地址。客户下单时经常把「武汉市洪山区」一起打进地址里，
  /// 直接拼 city+district+address 会变成「武汉 洪山区 武汉市洪山区珞喻路…」，
  /// 所以已经出现在 address 里的行政区别再重复一遍。
  String get fullAddress {
    final head = [city, district]
        .where((e) => e.isNotEmpty && !address.contains(e))
        .join(' ');
    return head.isEmpty ? address : '$head $address';
  }

  /// 主链下标，用于详情页的步骤条。-1 表示旁路（已取消）
  int get stepIndex => switch (status) {
        OrderStatus.dispatched => 0,
        OrderStatus.accepted => 1,
        OrderStatus.onTheWay => 2,
        OrderStatus.inService => 3,
        OrderStatus.completed => 4,
        OrderStatus.revisited => 4,
        _ => -1,
      };

  /// 列表卡片上的一句话提示
  String get statusHint => switch (status) {
        OrderStatus.dispatched => '客服已派单，等待你接单',
        OrderStatus.accepted => '已接单，出发前记得核对地址与配件',
        OrderStatus.onTheWay => '在路上，到场后先打卡再开工',
        OrderStatus.inService => '服务中，完工前需照片 / 签名 / 收款齐全',
        OrderStatus.completed => '已完工，等待回访',
        OrderStatus.revisited => '已回访，工单闭环',
        OrderStatus.cancelled => '工单已取消',
        _ => '',
      };

  factory Order.fromJson(Map<String, dynamic> j) {
    final next = j['allowedNext'];
    return Order(
      id: Api.asId(j['id']),
      orderNo: asText(j['orderNo']),
      customerName: asText(j['customerName']),
      customerPhone: asText(j['customerPhone']),
      city: asText(j['city']),
      district: asText(j['district']),
      address: asText(j['address']),
      lng: asDouble(j['lng']),
      lat: asDouble(j['lat']),
      productType: asText(j['productType']),
      serviceType: asText(j['serviceType']),
      requireTime: asText(j['requireTime']),
      remark: asText(j['remark']),
      status: asText(j['status']),
      statusLabel: asText(j['statusLabel']),
      allowedNext: next is List ? next.map((e) => '$e').toSet() : <String>{},
      technicianName: asText(j['technicianName']),
      dispatchCount: asInt(j['dispatchCount']),
      doorFee: asDouble(j['doorFee']),
      materialFee: asDouble(j['materialFee']),
      totalFee: asDouble(j['totalFee']),
      checkinAbnormal: asInt(j['checkinAbnormal']),
      evidenceOk: asInt(j['evidenceOk']),
      createdAt: asText(j['createdAt']),
      dispatchedAt: asText(j['dispatchedAt']),
      acceptedAt: asText(j['acceptedAt']),
      departedAt: asText(j['departedAt']),
      arrivedAt: asText(j['arrivedAt']),
      finishedAt: asText(j['finishedAt']),
    );
  }
}

/// 时间轴条目，来自 order_status_log
class OrderEvent {
  OrderEvent({
    required this.fromStatus,
    required this.toStatus,
    required this.operatorName,
    required this.client,
    required this.remark,
    required this.createdAt,
  });

  final String fromStatus;
  final String toStatus;
  final String operatorName;
  final String client;
  final String remark;
  final String createdAt;

  factory OrderEvent.fromJson(Map<String, dynamic> j) => OrderEvent(
        fromStatus: asText(j['fromStatus']),
        toStatus: asText(j['toStatus']),
        operatorName: asText(j['operatorName']),
        client: asText(j['client']),
        remark: asText(j['remark']),
        createdAt: asText(j['createdAt']),
      );

  String get timeLabel => fmtDateTime(createdAt);
}

/// 到场打卡结果
class CheckinResult {
  CheckinResult({
    required this.id,
    required this.checkinAt,
    required this.deviationM,
    required this.accuracyM,
    required this.addressText,
    required this.status,
    required this.statusLabel,
    required this.abnormalReason,
    required this.auditStatus,
    required this.auditStatusLabel,
    required this.auditRemark,
    required this.blocking,
    required this.tip,
  });

  final String id;
  final String checkinAt;
  final double deviationM;
  final double accuracyM;
  final String addressText;
  final String status;
  final String statusLabel;
  final String abnormalReason;
  final String auditStatus;
  final String auditStatusLabel;
  final String auditRemark;

  /// 仍在拦「开始服务」：异常且未通过审核
  final bool blocking;
  final String tip;

  bool get abnormal => status == 'ABNORMAL';
  bool get pendingAudit => auditStatus == 'PENDING';

  factory CheckinResult.fromJson(Map<String, dynamic> j) => CheckinResult(
        id: Api.asId(j['id']),
        checkinAt: asText(j['checkinAt']),
        deviationM: asDouble(j['deviationM']),
        accuracyM: asDouble(j['accuracyM']),
        addressText: asText(j['addressText']),
        status: asText(j['status']),
        statusLabel: asText(j['statusLabel']),
        abnormalReason: asText(j['abnormalReason']),
        auditStatus: asText(j['auditStatus']),
        auditStatusLabel: asText(j['auditStatusLabel']),
        auditRemark: asText(j['auditRemark']),
        blocking: j['blocking'] == true,
        tip: asText(j['tip']),
      );
}
