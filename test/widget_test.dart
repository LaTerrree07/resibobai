import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';

import 'support/test_app.dart';

void main() {
  testWidgets('first launch shows onboarding with brand name', (tester) async {
    final deps = await buildTestDependencies(onboardingCompleted: false);
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();
    expect(find.text('ResiboBai'), findsWidgets);
    expect(find.text('A home for your screenshots.'), findsOneWidget);
    expect(find.text('Naay resibo, walay lusot.'), findsOneWidget);
  });

  testWidgets('completed onboarding opens Home with approved headline', (
    tester,
  ) async {
    final deps = await buildTestDependencies();
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();
    expect(find.text('Find what matters.'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Library'), findsOneWidget);
    expect(find.text('Search'), findsOneWidget);
  });
}
