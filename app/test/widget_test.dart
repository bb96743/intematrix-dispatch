import 'package:flutter_test/flutter_test.dart';

import 'package:dispatch_app/main.dart';

void main() {
  testWidgets('未登录时展示登录页', (WidgetTester tester) async {
    await tester.pumpWidget(const DispatchApp());
    await tester.pump();

    expect(find.text('上门维修 · 师傅端'), findsOneWidget);
    expect(find.text('登录'), findsOneWidget);
  });
}
