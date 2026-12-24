import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/core/theme/app_theme.dart';
import 'package:resibobai/ui/core/widgets/app_widgets.dart';

void main() {
  testWidgets('primary button meets 48 dp touch target', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AppPrimaryButton(label: 'Import screenshots', onPressed: () {}),
        ),
      ),
    );
    final Size size = tester.getSize(find.byType(FilledButton));
    expect(size.height, greaterThanOrEqualTo(48));
    expect(size.height, lessThanOrEqualTo(52));
  });

  testWidgets('disabled busy button ignores taps', (tester) async {
    int taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AppPrimaryButton(label: 'Import', onPressed: () => taps++, busy: true),
        ),
      ),
    );
    await tester.tap(find.byType(FilledButton), warnIfMissed: false);
    expect(taps, 0);
    final FilledButton button = tester.widget(find.byType(FilledButton));
    expect(button.onPressed, isNull);
  });

  testWidgets('large text scaling does not overflow theme screen', (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
        child: const ResiboBaiApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('section heading is exposed as header semantics', (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(body: AppSectionHeading(title: 'Recently added')),
      ),
    );
    expect(
      tester.getSemantics(find.text('Recently added')),
      matchesSemantics(label: 'Recently added', isHeader: true),
    );
    handle.dispose();
  });
}
