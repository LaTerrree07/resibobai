import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/theme/app_theme.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/ui/core/widgets/tonal_controls.dart';
import 'package:resibobai/ui/screenshot_details/details_screen.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

Screenshot _shot(int id, {int categoryId = Category.othersId}) {
  return Screenshot(
    id: id,
    imagePath: 'images/shot_$id.png',
    originalFilename: 'shot_$id.png',
    categoryId: categoryId,
    categorySource: CategorySource.automatic,
    ocrText: '',
    searchText: '',
    ocrStatus: OcrStatus.recognized,
    ocrErrorCode: null,
    ocrAttempts: 1,
    importedAt: DateTime.utc(2026, 5, 1),
    updatedAt: DateTime.utc(2026, 5, 1),
    fileSizeBytes: 10,
    lifecycleStatus: LifecycleStatus.ready,
    searchFilename: 'shot_$id.png',
  );
}

void main() {
  testWidgets('tonal segmented control and choice tile use tonal states',
      (WidgetTester tester) async {
    String selected = 'a';
    String? changed;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Column(
              children: <Widget>[
                TonalSegmentedControl<String>(
                  selected: selected,
                  onChanged: (String value) {
                    changed = value;
                    setState(() => selected = value);
                  },
                  segments: const <TonalSegment<String>>[
                    TonalSegment<String>(
                      value: 'a',
                      label: 'Screenshots',
                      icon: Icons.photo_library_outlined,
                      key: ValueKey<String>('seg-a'),
                    ),
                    TonalSegment<String>(
                      value: 'b',
                      label: 'Folders',
                      icon: Icons.folder_outlined,
                      key: ValueKey<String>('seg-b'),
                    ),
                  ],
                ),
                TonalChoiceTile(
                  key: const ValueKey<String>('choice'),
                  label: 'Receipts',
                  selected: true,
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // No checkmarks on single-choice controls.
    expect(find.byIcon(Icons.check), findsNothing);
    expect(find.byIcon(Icons.check_circle), findsNothing);
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    expect(find.byIcon(Icons.radio_button_checked), findsNothing);
    expect(find.byIcon(Icons.radio_button_off), findsNothing);

    // 48 dp minimum touch targets.
    expect(tester.getSize(find.byKey(const ValueKey<String>('seg-a'))).height,
        greaterThanOrEqualTo(48));
    expect(tester.getSize(find.byKey(const ValueKey<String>('choice'))).height,
        greaterThanOrEqualTo(48));

    final SemanticsHandle handle = tester.ensureSemantics();
    final SemanticsData segA = tester
        .getSemantics(find.byKey(const ValueKey<String>('seg-a')))
        .getSemanticsData();
    expect(segA.flagsCollection.isSelected, Tristate.isTrue);
    expect(segA.flagsCollection.isButton, isTrue);
    final SemanticsData segB = tester
        .getSemantics(find.byKey(const ValueKey<String>('seg-b')))
        .getSemanticsData();
    expect(segB.flagsCollection.isSelected, Tristate.isFalse);
    final SemanticsData choice = tester
        .getSemantics(find.byKey(const ValueKey<String>('choice')))
        .getSemanticsData();
    expect(choice.flagsCollection.isSelected, Tristate.isTrue);
    expect(choice.flagsCollection.isButton, isTrue);
    handle.dispose();

    await tester.tap(find.byKey(const ValueKey<String>('seg-b')));
    await tester.pumpAndSettle();
    expect(changed, 'b');
    expect(selected, 'b');
    expect(tester.takeException(), isNull);
  });

  testWidgets('category selector uses tonal single-choice rows',
      (WidgetTester tester) async {
    final FakeScreenshotRepository repo = FakeScreenshotRepository(
      initial: <Screenshot>[_shot(1, categoryId: Category.receiptsId)],
    );
    final deps = await buildTestDependencies(screenshots: repo);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: DetailsScreen(dependencies: deps, screenshotId: 1),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(AppStrings.changeCategory));
    await tester.tap(find.text(AppStrings.changeCategory));
    await tester.pumpAndSettle();

    expect(find.byType(TonalChoiceTile), findsNWidgets(8));
    expect(find.byType(ListTile), findsNothing);
    expect(find.byIcon(Icons.radio_button_checked), findsNothing);
    expect(find.byIcon(Icons.radio_button_off), findsNothing);
    expect(find.byIcon(Icons.check_circle), findsNothing);

    final SemanticsHandle handle = tester.ensureSemantics();
    final SemanticsData receipts = tester
        .getSemantics(find.byKey(const ValueKey<String>('category-option-2')))
        .getSemanticsData();
    expect(receipts.flagsCollection.isSelected, Tristate.isTrue);
    final SemanticsData chats = tester
        .getSemantics(find.byKey(const ValueKey<String>('category-option-1')))
        .getSemanticsData();
    expect(chats.flagsCollection.isSelected, Tristate.isFalse);
    handle.dispose();

    await tester.tap(find.byKey(const ValueKey<String>('category-option-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.saveCategory));
    await tester.pumpAndSettle();
    final Screenshot row = (await repo.getById(1))!;
    expect(row.categoryId, Category.chatsId);
    expect(row.categorySource, CategorySource.manual);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings appearance options use tonal single-choice rows',
      (WidgetTester tester) async {
    final deps = await buildTestDependencies(
      screenshots: FakeScreenshotRepository(),
      themeMode: ThemeMode.light,
    );
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(AppStrings.settings));
    await tester.pumpAndSettle();

    expect(find.byType(TonalChoiceTile), findsNWidgets(3));
    expect(find.byIcon(Icons.check_circle), findsNothing);
    final SemanticsHandle handle = tester.ensureSemantics();
    final SemanticsData light = tester
        .getSemantics(find.bySemanticsLabel('Light theme'))
        .getSemanticsData();
    expect(light.flagsCollection.isSelected, Tristate.isTrue);
    expect(light.flagsCollection.isButton, isTrue);
    handle.dispose();

    await tester.tap(find.text(AppStrings.themeDark));
    await tester.pumpAndSettle();
    expect(deps.settings.themeMode, ThemeMode.dark);
    final SemanticsHandle handle2 = tester.ensureSemantics();
    final SemanticsData dark = tester
        .getSemantics(find.bySemanticsLabel('Dark theme'))
        .getSemanticsData();
    expect(dark.flagsCollection.isSelected, Tristate.isTrue);
    handle2.dispose();
    expect(tester.takeException(), isNull);
  });
}
