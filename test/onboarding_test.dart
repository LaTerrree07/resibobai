import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/app/settings_controller.dart';
import 'package:resibobai/core/constants/app_strings.dart';

import 'support/test_app.dart';

void main() {
  testWidgets('onboarding pages advance with Next and finish with Get started', (
    tester,
  ) async {
    final FakeSettingsRepository repo = FakeSettingsRepository(<String, String>{
      AppStrings.keyOnboardingCompleted: 'false',
    });
    final SettingsController settings = SettingsController(repo);
    await settings.load();
    final deps = await buildTestDependencies(onboardingCompleted: false);
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.onboarding1Title), findsOneWidget);
    expect(find.text(AppStrings.skip), findsOneWidget);

    await tester.tap(find.text(AppStrings.next));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.onboarding2Title), findsOneWidget);

    await tester.tap(find.text(AppStrings.next));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.onboarding3Title), findsOneWidget);

    await tester.tap(find.text(AppStrings.getStarted));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.homeHeadline), findsOneWidget);
    expect(deps.settings.onboardingCompleted, isTrue);
    expect(
      (deps.settings as Object),
      isNotNull,
    );
  });

  testWidgets('Skip completes onboarding and opens the shell', (tester) async {
    final deps = await buildTestDependencies(onboardingCompleted: false);
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();

    await tester.tap(find.text(AppStrings.skip));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.homeHeadline), findsOneWidget);
    expect(deps.settings.onboardingCompleted, isTrue);
  });

  testWidgets('page indicator exposes page position semantics', (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final deps = await buildTestDependencies(onboardingCompleted: false);
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Page 1 of 3'), findsOneWidget);
    await tester.tap(find.text(AppStrings.next));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Page 2 of 3'), findsOneWidget);
    handle.dispose();
  });
}
