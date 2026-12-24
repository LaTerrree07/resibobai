import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';

void main() {
  testWidgets('app shell starts with brand name', (WidgetTester tester) async {
    await tester.pumpWidget(const ResiboBaiApp());
    expect(find.text('ResiboBai'), findsOneWidget);
  });
}
