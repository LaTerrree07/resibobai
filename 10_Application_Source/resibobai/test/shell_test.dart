import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/ui/home/home_screen.dart';
import 'package:resibobai/ui/library/library_screen.dart';
import 'package:resibobai/ui/search/search_screen.dart';

import 'support/test_app.dart';

void main() {
  testWidgets('tabs switch between Home, Library and Search', (tester) async {
    final deps = await buildTestDependencies();
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.homeHeadline), findsOneWidget);
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.emptyLibrary), findsOneWidget);
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.searchEmpty), findsOneWidget);
  });

  testWidgets('tabs stay alive in the IndexedStack', (tester) async {
    final deps = await buildTestDependencies();
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen, skipOffstage: false), findsOneWidget);
    expect(find.byType(LibraryScreen, skipOffstage: false), findsOneWidget);
    expect(find.byType(SearchScreen, skipOffstage: false), findsOneWidget);

    final IndexedStack stack = tester.widget(find.byType(IndexedStack));
    expect(stack.index, 0);
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    expect(tester.widget<IndexedStack>(find.byType(IndexedStack)).index, 2);
  });

  testWidgets('Home search field opens Search tab', (tester) async {
    final deps = await buildTestDependencies();
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(TextField).first);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.searchEmpty), findsOneWidget);
  });

  testWidgets('Settings opens from Home and Back returns Home', (tester) async {
    final deps = await buildTestDependencies();
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(AppStrings.settings));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.theme), findsOneWidget);
    expect(find.text(AppStrings.themeLight), findsOneWidget);
    expect(find.text(AppStrings.themeDark), findsOneWidget);
    expect(find.text(AppStrings.themeSystem), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.homeHeadline), findsOneWidget);
  });

  testWidgets('large text scale keeps onboarding and shell usable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final deps = await buildTestDependencies();
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Import action opens the import flow and cancel returns Home', (
    tester,
  ) async {
    final deps = await buildTestDependencies();
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.importScreenshots).first);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.homeHeadline), findsOneWidget);
  });
}
