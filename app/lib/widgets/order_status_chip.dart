import 'package:material_ui/material_ui.dart';

import '../models/order.dart';

/// 工单状态胶囊。颜色和后端状态语义对齐：
/// 待接单用橙（要动作）、进行中用蓝紫（在途）、服务中用绿（现场）、完成用灰（归档）。
class OrderStatusChip extends StatelessWidget {
  const OrderStatusChip({super.key, required this.status, required this.label, this.dense = false});

  final String status;
  final String label;
  final bool dense;

  static (Color, Color) colorsOf(String status) => switch (status) {
        OrderStatus.dispatched => (const Color(0xFFD46B08), const Color(0xFFFFF3E6)),
        OrderStatus.accepted => (const Color(0xFF1677FF), const Color(0xFFEAF3FF)),
        OrderStatus.onTheWay => (const Color(0xFF722ED1), const Color(0xFFF3EBFF)),
        OrderStatus.inService => (const Color(0xFF0F7B4F), const Color(0xFFE8F8EF)),
        OrderStatus.completed => (const Color(0xFF5B6673), const Color(0xFFF0F2F5)),
        OrderStatus.revisited => (const Color(0xFF8C6D1F), const Color(0xFFFBF4E4)),
        OrderStatus.cancelled => (const Color(0xFF9A9A9A), const Color(0xFFF4F4F4)),
        _ => (const Color(0xFF5B6673), const Color(0xFFF0F2F5)),
      };

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = colorsOf(status);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 7 : 9, vertical: dense ? 2 : 3.5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(
        label,
        style: TextStyle(
          fontSize: dense ? 11 : 11.5,
          fontWeight: FontWeight.w600,
          color: fg,
          height: 1.2,
        ),
      ),
    );
  }
}
