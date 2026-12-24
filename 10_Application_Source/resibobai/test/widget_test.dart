import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';

void main() {
  testWidgets('app starts with ResiboBai branding and approved headline', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ResiboBaiApp());
    expect(find.text('ResiboBai'), findsWidgets);
    expect(find.text('Find what matters.'), findsOneWidget);
    expect(find.text('Naay resibo, walay lusot.'), findsOneWidget);
  });
}
