import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

Screenshot _shot(int id, String filename, String ocrText) => Screenshot(
  id: id,
  imagePath: 'images/$filename',
  originalFilename: filename,
  categoryId: Category.receiptsId,
  categorySource: CategorySource.manual,
  ocrText: ocrText,
  searchText: normalizeText(ocrText),
  ocrStatus: OcrStatus.recognized,
  ocrErrorCode: null,
  ocrAttempts: 1,
  importedAt: DateTime.utc(2026, 2, 1, 0, id),
  updatedAt: DateTime.utc(2026, 2, 1, 0, id),
  fileSizeBytes: 1024,
  lifecycleStatus: LifecycleStatus.ready,
  searchFilename: normalizeFilename(filename),
);

void main() {
  testWidgets('search, details and settings stay usable at 2x system text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final FakeScreenshotRepository repo = FakeScreenshotRepository(
      initial: <Screenshot>[
        _shot(
          1,
          'receipt.png',
          'Sample Payment\nGCash\nTransaction successful\nAmount: 85.00',
        ),
      ],
    );
    final deps = await buildTestDependencies(screenshots: repo);
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Search tab with a query.
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField).first, 'gcash');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('1 result'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Library -> Details with action labels and delete dialog.
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('receipt.png'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('receipt.png'));
    await tester.pumpAndSettle();
    expect(find.byTooltip(AppStrings.share), findsOneWidget);
    expect(find.byTooltip(AppStrings.archiveActions), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip(AppStrings.archiveActions));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.delete));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.deleteTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text(AppStrings.cancel));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // Settings with storage/privacy/about sections.
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(AppStrings.settings));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.storagePrivacy), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
