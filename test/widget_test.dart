import 'package:flutter_test/flutter_test.dart';
import 'package:ebus_xpress/main.dart';

void main() {
  testWidgets('App launches successfully', (WidgetTester tester) async {
    await tester.pumpWidget(const EBusXpressApp());
    await tester.pump();
    expect(find.text('E-Bus Xpress'), findsAny);
  });
}
