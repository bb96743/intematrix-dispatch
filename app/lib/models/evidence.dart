import '../core/api.dart';

/// 一张过程照片。水印文本与拍摄时间由服务端复核，
/// 客户端只负责把「工单号 + 拍摄时间 + 坐标」烧进画面。
class EvidencePhoto {
  EvidencePhoto({
    required this.id,
    required this.photoType,
    required this.url,
    required this.watermarkText,
    required this.shotAt,
    required this.lng,
    required this.lat,
  });

  final String id;
  final String photoType;
  final String url;
  final String watermarkText;
  final String shotAt;
  final double lng;
  final double lat;

  String get typeLabel => photoTypeLabel(photoType);

  factory EvidencePhoto.fromJson(Map<String, dynamic> j) => EvidencePhoto(
        id: Api.asId(j['id']),
        photoType: asText(j['photoType']),
        url: asText(j['url']),
        watermarkText: asText(j['watermarkText']),
        shotAt: asText(j['shotAt']),
        lng: asDouble(j['shotLng']),
        lat: asDouble(j['shotLat']),
      );
}

String photoTypeLabel(String type) => switch (type) {
      'BEFORE' => '安装前',
      'AFTER' => '安装后',
      'SITE' => '现场',
      _ => type,
    };

class EvidenceSignature {
  EvidenceSignature({
    required this.customerName,
    required this.imageUrl,
    required this.signedAt,
    required this.signIp,
  });

  final String customerName;
  final String imageUrl;
  final String signedAt;
  final String signIp;

  factory EvidenceSignature.fromJson(Map<String, dynamic> j) => EvidenceSignature(
        customerName: asText(j['customerName']),
        imageUrl: asText(j['imageUrl']),
        signedAt: asText(j['signedAt']),
        signIp: asText(j['signIp']),
      );
}

class EvidenceCharge {
  EvidenceCharge({
    required this.doorFee,
    required this.materialFee,
    required this.totalFee,
    required this.payMethod,
    required this.payStatus,
    required this.payChannel,
    required this.cashReceiver,
    required this.paidAt,
    required this.remark,
  });

  final double doorFee;
  final double materialFee;
  final double totalFee;
  final String payMethod;
  final String payStatus;
  final String payChannel;
  final String cashReceiver;
  final String paidAt;
  final String remark;

  bool get paid => payStatus == 'PAID';

  String get methodLabel => payMethod == 'CASH' ? '现金' : '扫码';

  factory EvidenceCharge.fromJson(Map<String, dynamic> j) => EvidenceCharge(
        doorFee: asDouble(j['doorFee']),
        materialFee: asDouble(j['materialFee']),
        totalFee: asDouble(j['totalFee']),
        payMethod: asText(j['payMethod']),
        payStatus: asText(j['payStatus']),
        payChannel: asText(j['payChannel']),
        cashReceiver: asText(j['cashReceiver']),
        paidAt: asText(j['paidAt']),
        remark: asText(j['remark']),
      );
}
