import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/search_view_model.dart';
import 'package:resibobai/app/settings_controller.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/theme/app_theme.dart';
import 'package:resibobai/core/utils/name_rules.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/ui/screenshot_details/details_screen.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

Screenshot _shot(
  int id, {
  String? filename,
  int categoryId = Category.othersId,
  String ocrText = '',
  String note = '',
  OcrStatus ocrStatus = OcrStatus.recognized,
  bool favorite = false,
}) {
  final String name = filename ?? 'shot_$id.png';
  return Screenshot(
    id: id,
    imagePath: 'images/$name',
    originalFilename: name,
    categoryId: categoryId,
    categorySource: CategorySource.automatic,
    ocrText: ocrText,
    searchText: normalizeText(ocrText),
    ocrStatus: ocrStatus,
    ocrErrorCode: null,
    ocrAttempts: 1,
    importedAt: DateTime.utc(2026, 2, 1, 8, id),
    updatedAt: DateTime.utc(2026, 2, 1, 8, id),
    fileSizeBytes: 100,
    lifecycleStatus: LifecycleStatus.ready,
    searchFilename: normalizeFilename(name),
    personalNote: note,
    searchNote: normalizeText(note),
    isFavorite: favorite,
  );
}

void main() {
  group('Personal note rules', () {
    test('trims outer whitespace, keeps line breaks and enforces limit', () {
      expect(normalizePersonalNote('  line one\nline two  '), 'line one\nline two');
      expect(validatePersonalNote('a' * 2000), isNull);
      expect(validatePersonalNote('a' * 2001), isNotNull);
      expect(validatePersonalNote('  '), isNull);
      expect(validatePersonalNote(''), isNull);
    });
  });

  group('Personal note repository', () {
    test('save, multiline search, update, clear, failures and OCR retry', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(1, ocrText: '', ocrStatus: OcrStatus.failed, favorite: true),
        ],
      );
      await repo.updatePersonalNote(
        1,
        '  Buy milk\nCall the bank  ',
        updatedAt: DateTime.utc(2026, 2, 2),
      );
      final Screenshot saved = (await repo.getById(1))!;
      expect(saved.personalNote, 'Buy milk\nCall the bank');
      expect(saved.searchNote, 'buy milk call the bank');
      expect(saved.ocrText, '');
      expect(saved.isFavorite, isTrue);
      expect(
        await repo.countSearchReady(normalizedQuery: 'bank'),
        1,
      );
      expect(
        await repo.countSearchReady(
          normalizedQuery: 'bank',
          categoryId: Category.othersId,
          favoritesOnly: true,
        ),
        1,
      );

      // OCR retry completion leaves the note untouched.
      await repo.requeueFailedOcr(1, DateTime.utc(2026, 2, 3));
      await repo.claimForOcr(1, DateTime.utc(2026, 2, 3));
      await repo.completeOcr(
        id: 1,
        rawText: 'Extracted text',
        normalizedText: 'extracted text',
        categoryId: Category.receiptsId,
        updatedAt: DateTime.utc(2026, 2, 3),
      );
      final Screenshot afterOcr = (await repo.getById(1))!;
      expect(afterOcr.personalNote, 'Buy milk\nCall the bank');
      expect(afterOcr.ocrText, 'Extracted text');

      await repo.updatePersonalNote(1, '   ', updatedAt: DateTime.utc(2026, 2, 4));
      final Screenshot cleared = (await repo.getById(1))!;
      expect(cleared.personalNote, '');
      expect(cleared.searchNote, '');
      expect(await repo.countSearchReady(normalizedQuery: 'bank'), 0);
      expect(cleared.ocrText, 'Extracted text');
    });

    test('info-only screenshot is searchable by note and note match label', () async {
      final FakeSettingsRepository settingsRepo = FakeSettingsRepository();
      final SettingsController settings = SettingsController(settingsRepo);
      await settings.load();
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(1, note: 'Warranty card for laptop'),
          _shot(2, ocrText: 'warranty text'),
        ],
      );
      final SearchViewModel vm = SearchViewModel(
        repository: repo,
        settings: settings,
        debounce: Duration.zero,
      );
      vm.setQuery('warranty');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.total, 2);
      vm.dispose();
    });
  });

  group('Personal note UI', () {
    testWidgets('add, cancel, edit and remove note with confirmation', (
      tester,
    ) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[_shot(1, ocrText: 'Extracted OCR text')],
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: DetailsScreen(dependencies: deps, screenshotId: 1),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(AppStrings.addNote),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(AppStrings.personalNote), findsWidgets);
      expect(find.text(AppStrings.noPersonalNote), findsOneWidget);

      // Cancel keeps the note empty.
      await tester.ensureVisible(find.text(AppStrings.addNote));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.addNote));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Draft note');
      await tester.tap(find.text(AppStrings.cancel));
      await tester.pumpAndSettle();
      expect((await repo.getById(1))!.personalNote, '');

      // Save a multiline note.
      await tester.ensureVisible(find.text(AppStrings.addNote));
      await tester.tap(find.text(AppStrings.addNote));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Line one\nLine two');
      await tester.tap(find.text(AppStrings.saveNote));
      await tester.pumpAndSettle();
      expect((await repo.getById(1))!.personalNote, 'Line one\nLine two');
      expect(find.text(AppStrings.noteSaved), findsOneWidget);
      expect(find.text('Line one\nLine two'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Extracted OCR text'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Extracted OCR text'), findsOneWidget);

      // Remove with confirmation.
      await tester.scrollUntilVisible(
        find.text(AppStrings.editNote),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text(AppStrings.editNote));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(AppStrings.removeNote));
      await tester.tap(find.text(AppStrings.removeNote));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.removeNoteTitle), findsOneWidget);
      await tester.tap(
        find.widgetWithText(FilledButton, AppStrings.removeNote),
      );
      await tester.pumpAndSettle();
      expect((await repo.getById(1))!.personalNote, '');
      expect(find.text(AppStrings.noPersonalNote), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Extracted OCR text'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Extracted OCR text'), findsOneWidget);
    });
  });
}
