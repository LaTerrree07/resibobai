import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/theme/app_theme.dart';
import 'package:resibobai/core/utils/name_rules.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/data/services/archive_storage_service.dart';
import 'package:resibobai/ui/screenshot_details/details_screen.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

final List<int> _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

Screenshot _shot(int id, String filename, {String ocrText = ''}) => Screenshot(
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
  importedAt: DateTime.utc(2026, 2, 1, 8, 30),
  updatedAt: DateTime.utc(2026, 2, 1, 8, 30),
  fileSizeBytes: 1024,
  lifecycleStatus: LifecycleStatus.ready,
  searchFilename: normalizeFilename(filename),
);

void main() {
  group('Display name rules', () {
    test('trims, validates length and rejects blank or control chars', () {
      expect(validateDisplayName('  Coffee receipt  '), isNull);
      expect(validateDisplayName('   '), AppStrings.enterName);
      expect(validateDisplayName('a' * 101), AppStrings.nameTooLong);
      expect(validateDisplayName('a' * 100), isNull);
      expect(validateDisplayName('line\nbreak'), AppStrings.nameControlChars);
      expect(validateDisplayName('tab\there'), AppStrings.nameControlChars);
      expect(validateDisplayName('Ünïcødé 漢字 100'), isNull);
    });
  });

  group('Display name repository behavior', () {
    test('rename, search, reset and original fields unchanged', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[_shot(1, 'original.png', ocrText: 'Total 85.00')],
      );
      await repo.updateDisplayName(
        1,
        '  June Receipt  ',
        updatedAt: DateTime.utc(2026, 2, 2),
      );
      final Screenshot renamed = (await repo.getById(1))!;
      expect(renamed.displayTitle, 'June Receipt');
      expect(renamed.originalFilename, 'original.png');
      expect(renamed.imagePath, 'images/original.png');
      expect(renamed.searchDisplayName, 'june receipt');
      expect(renamed.searchText, 'total 85.00');

      Future<int> search(String q) => repo.countSearchReady(
        normalizedQuery: normalizeText(q),
      );
      expect(await search('JUNE'), 1);
      expect(await search('original.png'), 1);
      expect(await search('total 85'), 1);

      await repo.updateDisplayName(
        1,
        null,
        updatedAt: DateTime.utc(2026, 2, 3),
      );
      final Screenshot reset = (await repo.getById(1))!;
      expect(reset.displayName, isNull);
      expect(reset.displayTitle, 'original.png');
      expect(reset.searchDisplayName, '');
      expect(await search('june'), 0);
    });
  });

  group('Details rename UI', () {
    testWidgets('saves a valid name, keeps it on failure, and resets', (
      tester,
    ) async {
      final Directory temp = Directory.systemTemp.createTempSync(
        'resibobai_m14a_',
      );
      addTearDown(() {
        try {
          temp.deleteSync(recursive: true);
        } catch (_) {}
      });
      final ArchiveStorageService storage = ArchiveStorageService(
        rootPath: '${temp.path}${Platform.pathSeparator}archive',
      );
      final File file = File(storage.absolutePathFor('images/original.png'));
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(_png);
      final List<int> bytesBefore = file.readAsBytesSync();
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[_shot(1, 'original.png', ocrText: 'Total 85.00')],
      );
      final deps = await buildTestDependencies(
        screenshots: repo,
        storage: storage,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: DetailsScreen(dependencies: deps, screenshotId: 1),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('original.png'), findsOneWidget);

      await tester.tap(find.byTooltip(AppStrings.renameScreenshot));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.renameScreenshot), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'original.png',
      );

      await tester.enterText(find.byType(TextField), '   ');
      await tester.tap(find.text(AppStrings.save));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.enterName), findsOneWidget);
      expect((await repo.getById(1))!.displayName, isNull);

      await tester.enterText(find.byType(TextField), '  June Receipt ');
      await tester.tap(find.text(AppStrings.save));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.renameScreenshot), findsNothing);
      expect(find.text('June Receipt'), findsOneWidget);
      expect((await repo.getById(1))!.displayTitle, 'June Receipt');
      expect(file.readAsBytesSync(), bytesBefore);
      expect(file.existsSync(), isTrue);

      await tester.tap(find.byTooltip(AppStrings.renameScreenshot));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.resetToOriginal), findsOneWidget);
      await tester.ensureVisible(find.text(AppStrings.resetToOriginal));
      await tester.tap(find.text(AppStrings.resetToOriginal));
      await tester.pumpAndSettle();
      expect(find.text('original.png'), findsOneWidget);
      expect((await repo.getById(1))!.displayName, isNull);
    });
  });
}
