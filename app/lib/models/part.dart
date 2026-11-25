import '../core/api.dart';

class Part {
  Part({
    required this.id,
    required this.partCode,
    required this.partName,
    required this.category,
    required this.unit,
    required this.price,
    required this.stock,
    required this.safetyStock,
    required this.lowStock,
    required this.onHand,
  });

  final String id;
  final String partCode;
  final String partName;
  final String category;
  final String unit;
  final double price;
  final int stock;
  final int safetyStock;
  final bool lowStock;

  /// 本人已领未核销数量，决定能核销/退库多少
  final int onHand;

  factory Part.fromJson(Map<String, dynamic> j) => Part(
        id: Api.asId(j['id']),
        partCode: asText(j['partCode']),
        partName: asText(j['partName']),
        category: asText(j['category']),
        unit: asText(j['unit']),
        price: asDouble(j['price']),
        stock: asInt(j['stock']),
        safetyStock: asInt(j['safetyStock']),
        lowStock: j['lowStock'] == true,
        onHand: asInt(j['onHand']),
      );
}
