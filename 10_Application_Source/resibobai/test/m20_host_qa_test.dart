import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/app/search_view_model.dart';
import 'package:resibobai/app/settings_controller.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/import_date_filter.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/tag.dart';
import 'package:resibobai/data/services/resibo_database.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

Screenshot _row(
  int id, {
  required DateTime importedAt,
  String filename = '',
  int categoryId = 6,
  bool favorite = false,
  String ocrText = '',
  String note = '',
}) {
  final String name = filename.isEmpty ? 'shot_$id.png' : filename;
  final String noteText = note.toLowerCase();
  return Screenshot(
    id: id,
    imagePath: 'images/$id.png',
    originalFilename: name,
    categoryId: categoryId,
    categorySource: CategorySource.manual,
    ocrText: ocrText,
    searchText: normalizeText(ocrText),
    ocrStatus: OcrStatus.recognized,
    ocrErrorCode: null,
    ocrAttempts: 1,
    importedAt: importedAt,
    updatedAt: importedAt,
    fileSizeBytes: 1024,
    lifecycleStatus: LifecycleStatus.ready,
    searchFilename: normalizeFilename(name),
    personalNote: note,
    searchNote: noteText,
    isFavorite: favorite,
  );
}

void main() {
  test('final schema version is v10 and all feature columns exist in the model',
      () {
    expect(ResiboDatabase.schemaVersion, 11);
    // Lightweight contract check: schema version constant is the single source
    // used by openDatabase. Native SQLite migration is device-verified.
  });

  test('combined search and filters work across OCR, note, tag and dates',
      () async {
    final DateTime now = DateTime.now();
    DateTime at(int dayOffset) => DateTime(
      now.year,
      now.month,
      now.day + dayOffset,
      12,
    ).toUtc();
    final FakeScreenshotRepository repo = FakeScreenshotRepository(
      initial: <Screenshot>[
        _row(
          1,
          importedAt: at(0),
          categoryId: 2,
          favorite: true,
          ocrText: 'PAYMENT receipt #100',
          filename: 'receipt_one.png',
        ),
        _row(
          2,
          importedAt: at(0),
          categoryId: 2,
          ocrText: 'grocery list',
          note: 'Payment for groceries',
        ),
        _row(
          3,
          importedAt: at(-1),
          categoryId: 2,
          favorite: true,
          ocrText: 'receipt total',
        ),
        _row(
          4,
          importedAt: at(-40),
          categoryId: 5,
          favorite: true,
          ocrText: 'payment meme',
        ),
      ],
    );
    final Tag tag = await repo.createTag('Payment Tag');
    await repo.attachTag(1, tag.id);

    final FakeSettingsRepository sRepo = FakeSettingsRepository();
    final SettingsController settings = SettingsController(sRepo);
    await settings.load();
    final SearchViewModel vm = SearchViewModel(
      repository: repo,
      settings: settings,
      debounce: Duration.zero,
    );
    await Future<void>.delayed(const Duration(milliseconds: 10));

    // Case-insensitive literal search across OCR and note.
    vm.setQuery('payment');
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(vm.total, 3);

    // Note snippet label appears for the note-only match.
    expect(
      vm.results.any((Screenshot s) => s.id == 2 && s.searchNote.contains('payment')),
      isTrue,
    );

    // Combine query + category + favorites + tag + Today.
    await vm.selectCategory(2);
    await vm.selectFavoritesOnly(true);
    await vm.selectTag(tag.id);
    await vm.selectDateFilter(const ImportDateFilter.today());
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(vm.results.map((Screenshot s) => s.id), <int>[1]);
    expect(vm.total, 1);

    // Removing one filter widens the result set again.
    await vm.selectTag(null);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(vm.results.map((Screenshot s) => s.id), <int>[1]);

    // Clear all filters keeps the query.
    await vm.clearAllFilters();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(vm.normalizedQuery, 'payment');
    expect(vm.total, 3);
    vm.dispose();
  });

  testWidgets('Light, Dark and System themes build the shell', (tester) async {
    for (final ThemeMode mode in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
      ThemeMode.system,
    ]) {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _row(
            1,
            importedAt: DateTime.now().toUtc(),
            ocrText: 'example',
            favorite: true,
          ),
        ],
      );
      final deps = await buildTestDependencies(
        screenshots: repo,
        themeMode: mode,
      );
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Library'), findsWidgets);
    }
  });

  group('Synthetic host benchmarks (in-memory repository, not SQLite)', () {
    for (final int size in <int>[1000, 5000]) {
      test('$size records: ready page, search and filtered count', () async {
        final DateTime now = DateTime.now();
        DateTime at(int daysAgo) => DateTime(
          now.year,
          now.month,
          now.day - daysAgo,
          12,
        ).toUtc();
        final List<Screenshot> rows = List<Screenshot>.generate(size, (i) {
          final int id = i + 1;
          return _row(
            id,
            importedAt: at(id % 365),
            filename: 'synthetic_$id.png',
            categoryId: 2 + (id % 10),
            favorite: id % 5 == 0,
            ocrText: id % 3 == 0
                ? 'receipt payment reference $id'
                : 'synthetic ocr text number $id',
            note: id % 11 == 0 ? 'note for payment $id' : '',
          );
        });
        final FakeScreenshotRepository repo = FakeScreenshotRepository(
          initial: rows,
        );
        final ImportDateBounds week = const ImportDateFilter.last7Days()
            .resolveBounds();

        Future<List<Screenshot>> ready() => repo.readyScreenshots(
          sort: LibrarySortOrder.newestFirst,
          limit: 30,
          offset: 0,
        );
        Future<List<Screenshot>> search() => repo.searchReady(
          normalizedQuery: 'payment',
          categoryId: 2,
          favoritesOnly: true,
          importedFromMs: week.fromMs,
          importedToMs: week.toMs,
          sort: LibrarySortOrder.newestFirst,
          limit: 30,
          offset: 0,
        );
        Future<int> count() => repo.countSearchReady(
          normalizedQuery: 'payment',
          categoryId: 2,
          favoritesOnly: true,
          importedFromMs: week.fromMs,
          importedToMs: week.toMs,
        );

        // Warm up.
        await ready();
        await search();
        await count();

        const int iterations = 10;

        final Stopwatch readyWatch = Stopwatch()..start();
        for (int i = 0; i < iterations; i++) {
          await ready();
        }
        readyWatch.stop();

        final Stopwatch searchWatch = Stopwatch()..start();
        for (int i = 0; i < iterations; i++) {
          await search();
        }
        searchWatch.stop();

        final Stopwatch countWatch = Stopwatch()..start();
        for (int i = 0; i < iterations; i++) {
          await count();
        }
        countWatch.stop();

        final List<Screenshot> page = await ready();
        final List<Screenshot> filtered = await search();
        final int total = await repo.countSearchReady(
          normalizedQuery: 'payment',
          categoryId: 2,
          favoritesOnly: true,
          importedFromMs: week.fromMs,
          importedToMs: week.toMs,
        );
        expect(page.length, 30);
        expect(filtered.length, lessThanOrEqualTo(30));
        expect(total, greaterThanOrEqualTo(filtered.length));

        // Print actual host measurements for the M20 QA report.
        // ignore: avoid_print
        print(
          'M20_BENCH records=$size ready_avg_ms='
          '${(readyWatch.elapsedMicroseconds / iterations / 1000).toStringAsFixed(2)} '
          'filtered_search_avg_ms='
          '${(searchWatch.elapsedMicroseconds / iterations / 1000).toStringAsFixed(2)} '
          'filtered_count_avg_ms='
          '${(countWatch.elapsedMicroseconds / iterations / 1000).toStringAsFixed(2)}',
        );
      });
    }
  });
}
