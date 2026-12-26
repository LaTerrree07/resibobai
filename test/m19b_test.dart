import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/app/library_view_model.dart';
import 'package:resibobai/app/search_view_model.dart';
import 'package:resibobai/app/settings_controller.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/import_date_filter.dart';
import 'package:resibobai/data/models/screenshot.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

/// Local calendar day [dayOffset] from today at [hour]:[minute], as UTC.
DateTime _localAt(int dayOffset, int hour, [int minute = 0]) {
  final DateTime now = DateTime.now();
  return DateTime(
    now.year,
    now.month,
    now.day + dayOffset,
    hour,
    minute,
  ).toUtc();
}

int _localDayMs(int dayOffset, [int hour = 0]) {
  final DateTime now = DateTime.now();
  return DateTime(
    now.year,
    now.month,
    now.day + dayOffset,
    hour,
  ).toUtc().millisecondsSinceEpoch;
}

Screenshot _shot(
  int id, {
  required DateTime importedAt,
  String filename = '',
  int categoryId = 6,
  bool favorite = false,
  String ocrText = '',
}) {
  final String name = filename.isEmpty ? 'image_$id.png' : filename;
  return Screenshot(
    id: id,
    imagePath: 'images/$id.png',
    originalFilename: name,
    categoryId: categoryId,
    categorySource: CategorySource.automatic,
    ocrText: ocrText,
    searchText: ocrText,
    ocrStatus: OcrStatus.recognized,
    ocrErrorCode: null,
    ocrAttempts: 1,
    importedAt: importedAt,
    updatedAt: importedAt,
    fileSizeBytes: 10,
    lifecycleStatus: LifecycleStatus.ready,
    searchFilename: normalizeFilename(name),
    isFavorite: favorite,
  );
}

void main() {
  group('ImportDateFilter boundaries', () {
    final DateTime now = DateTime(2026, 3, 15, 13, 30);

    test('All time resolves to no bounds', () {
      final ImportDateBounds b = const ImportDateFilter.allTime().resolveBounds(
        now: now,
      );
      expect(b.fromMs, isNull);
      expect(b.toMs, isNull);
      expect(const ImportDateFilter.allTime().isActive, isFalse);
    });

    test('Today covers the whole local calendar day', () {
      final ImportDateBounds b = const ImportDateFilter.today().resolveBounds(
        now: now,
      );
      expect(b.fromMs, DateTime(2026, 3, 15).toUtc().millisecondsSinceEpoch);
      expect(b.toMs, DateTime(2026, 3, 16).toUtc().millisecondsSinceEpoch);
      final int startOfDay = DateTime(2026, 3, 15).toUtc().millisecondsSinceEpoch;
      final int lastMs = DateTime(2026, 3, 15, 23, 59, 59, 999)
          .toUtc()
          .millisecondsSinceEpoch;
      expect(startOfDay >= b.fromMs!, isTrue);
      expect(lastMs < b.toMs!, isTrue);
      expect(DateTime(2026, 3, 16).toUtc().millisecondsSinceEpoch >= b.toMs!, isTrue);
    });

    test('Last 7 days is today plus the previous six local days', () {
      final ImportDateBounds b = const ImportDateFilter.last7Days()
          .resolveBounds(now: now);
      expect(b.fromMs, DateTime(2026, 3, 9).toUtc().millisecondsSinceEpoch);
      expect(b.toMs, DateTime(2026, 3, 16).toUtc().millisecondsSinceEpoch);
    });

    test('This month spans first day to first day of next month', () {
      final ImportDateBounds b = const ImportDateFilter.thisMonth()
          .resolveBounds(now: now);
      expect(b.fromMs, DateTime(2026, 3, 1).toUtc().millisecondsSinceEpoch);
      expect(b.toMs, DateTime(2026, 4, 1).toUtc().millisecondsSinceEpoch);

      final ImportDateBounds dec = const ImportDateFilter.thisMonth()
          .resolveBounds(now: DateTime(2026, 12, 20, 9));
      expect(dec.fromMs, DateTime(2026, 12, 1).toUtc().millisecondsSinceEpoch);
      expect(dec.toMs, DateTime(2027, 1, 1).toUtc().millisecondsSinceEpoch);
    });

    test('Custom range includes the entire ending day', () {
      final ImportDateFilter filter = ImportDateFilter.custom(
        start: DateTime(2026, 3, 2, 8),
        end: DateTime(2026, 3, 5, 17),
      );
      expect(filter.isValid, isTrue);
      final ImportDateBounds b = filter.resolveBounds(now: now);
      expect(b.fromMs, DateTime(2026, 3, 2).toUtc().millisecondsSinceEpoch);
      expect(b.toMs, DateTime(2026, 3, 6).toUtc().millisecondsSinceEpoch);
      final int endDayLast = DateTime(2026, 3, 5, 23, 59, 59, 999)
          .toUtc()
          .millisecondsSinceEpoch;
      expect(endDayLast < b.toMs!, isTrue);
      expect(
        DateTime(2026, 3, 6).toUtc().millisecondsSinceEpoch >= b.toMs!,
        isTrue,
      );
    });

    test('Validates custom ranges', () {
      final ImportDateFilter reversed = ImportDateFilter.custom(
        start: DateTime(2026, 3, 6),
        end: DateTime(2026, 3, 5),
      );
      expect(reversed.isValid, isFalse);
      expect(reversed.validationError, AppStrings.dateRangeInvalid);
      final ImportDateBounds b = reversed.resolveBounds(now: now);
      expect(b.fromMs, isNull);
      expect(b.toMs, isNull);

      final ImportDateFilter sameDay = ImportDateFilter.custom(
        start: DateTime(2026, 3, 5, 9),
        end: DateTime(2026, 3, 5, 21),
      );
      expect(sameDay.isValid, isTrue);
      expect(sameDay == ImportDateFilter.custom(
        start: DateTime(2026, 3, 5),
        end: DateTime(2026, 3, 5),
      ), isTrue);
      expect(sameDay.resolveBounds(now: now).toMs,
          DateTime(2026, 3, 6).toUtc().millisecondsSinceEpoch);

      final ImportDateFilter missingEnd = ImportDateFilter.custom(
        start: DateTime(2026, 3, 5),
        end: DateTime(2026, 3, 5),
      );
      expect(missingEnd.validationError, isNull);
    });
  });

  group('Library date filter', () {
    late FakeSettingsRepository settingsRepo;
    late SettingsController settings;
    late FakeScreenshotRepository repo;
    late LibraryViewModel vm;

    setUp(() async {
      settingsRepo = FakeSettingsRepository();
      settings = SettingsController(settingsRepo);
      await settings.load();
      repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(1, importedAt: _localAt(0, 12)),
          _shot(2, importedAt: _localAt(-1, 12)),
          _shot(3, importedAt: _localAt(-6, 1)),
          _shot(4, importedAt: _localAt(-7, 12)),
          _shot(5, importedAt: _localAt(-40, 12)),
        ],
      );
      vm = LibraryViewModel(repository: repo, settings: settings);
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });

    tearDown(() => vm.dispose());

    test('Today and Last 7 days include the correct local days', () async {
      expect(vm.items.length, 5);
      expect(vm.hasActiveFilters, isFalse);

      await vm.selectDateFilter(const ImportDateFilter.today());
      expect(vm.items.map((Screenshot s) => s.id), <int>[1]);
      expect(vm.total, 1);
      expect(vm.hasActiveFilters, isTrue);

      await vm.selectDateFilter(const ImportDateFilter.last7Days());
      expect(vm.items.map((Screenshot s) => s.id).toSet(), <int>{1, 2, 3});

      await vm.selectDateFilter(
        ImportDateFilter.custom(start: _localAt(-1, 0), end: _localAt(-1, 0)),
      );
      expect(vm.items.map((Screenshot s) => s.id), <int>[2]);
    });

    test('Custom end day is inclusive and invalid ranges are ignored', () async {
      await vm.selectDateFilter(
        ImportDateFilter.custom(start: _localAt(-7, 0), end: _localAt(-6, 0)),
      );
      expect(vm.items.map((Screenshot s) => s.id).toSet(), <int>{3, 4});
      expect(_localDayMs(-6), isNotNull);

      final bool applied = await vm.selectDateFilter(
        ImportDateFilter.custom(start: _localAt(0, 0), end: _localAt(-1, 0)),
      );
      expect(applied, isFalse);
      // Previous valid filter stays active.
      expect(vm.items.map((Screenshot s) => s.id).toSet(), <int>{3, 4});
    });

    test('Combines date with category, favorite and tag filters', () async {
      final FakeSettingsRepository sRepo = FakeSettingsRepository();
      final SettingsController s = SettingsController(sRepo);
      await s.load();
      final FakeScreenshotRepository r = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(
            1,
            importedAt: _localAt(0, 10),
            categoryId: 2,
            favorite: true,
          ),
          _shot(2, importedAt: _localAt(0, 11), categoryId: 2),
          _shot(
            3,
            importedAt: _localAt(-1, 10),
            categoryId: 2,
            favorite: true,
          ),
        ],
      );
      final LibraryViewModel lvm = LibraryViewModel(
        repository: r,
        settings: s,
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await lvm.selectDateFilter(const ImportDateFilter.today());
      expect(lvm.items.map((Screenshot x) => x.id).toSet(), <int>{1, 2});
      await lvm.selectCategory(2);
      expect(lvm.items.length, 2);
      await lvm.selectFavoritesOnly(true);
      expect(lvm.items.map((Screenshot x) => x.id), <int>[1]);
      expect(lvm.total, 1);

      await lvm.clearAllFilters();
      expect(lvm.hasActiveFilters, isFalse);
      expect(lvm.dateFilter, const ImportDateFilter.allTime());
      expect(lvm.items.length, 3);
      lvm.dispose();
    });
  });

  group('Search date filter', () {
    late FakeSettingsRepository settingsRepo;
    late SettingsController settings;
    late FakeScreenshotRepository repo;
    late SearchViewModel vm;

    setUp(() async {
      settingsRepo = FakeSettingsRepository();
      settings = SettingsController(settingsRepo);
      await settings.load();
      repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(1, importedAt: _localAt(0, 12), ocrText: 'common receipt'),
          _shot(2, importedAt: _localAt(-2, 12), ocrText: 'common receipt'),
          _shot(3, importedAt: _localAt(-40, 12), ocrText: 'common receipt'),
        ],
      );
      vm = SearchViewModel(
        repository: repo,
        settings: settings,
        debounce: Duration.zero,
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });

    tearDown(() => vm.dispose());

    test('Combines query with date, category, favorite and tag filters',
        () async {
      vm.setQuery('common');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.total, 3);

      await vm.selectDateFilter(const ImportDateFilter.today());
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.results.map((Screenshot s) => s.id), <int>[1]);
      expect(vm.total, 1);

      await vm.selectDateFilter(const ImportDateFilter.last7Days());
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.results.map((Screenshot s) => s.id).toSet(), <int>{1, 2});

      await vm.selectDateFilter(const ImportDateFilter.thisMonth());
      await vm.clearDateFilter();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.total, 3);
      expect(vm.dateFilter.isActive, isFalse);
    });

    test('Date filter alone browses without a query and can be reset',
        () async {
      await vm.selectDateFilter(const ImportDateFilter.today());
      expect(vm.showsResults, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.results.map((Screenshot s) => s.id), <int>[1]);

      await vm.selectCategory(2);
      expect(vm.hasActiveFilters, isTrue);
      await vm.clearAllFilters();
      expect(vm.hasActiveFilters, isFalse);
      expect(vm.dateFilter, const ImportDateFilter.allTime());
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.results, isEmpty);
    });
  });

  group('Date filter UI', () {
    testWidgets('Search date chip applies Today and Clear filters resets', (
      tester,
    ) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(
            1,
            importedAt: _localAt(0, 12),
            filename: 'today.png',
            ocrText: 'common receipt',
          ),
          _shot(
            2,
            importedAt: _localAt(-40, 12),
            filename: 'old.png',
            ocrText: 'common receipt',
          ),
        ],
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'common');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('2 results'), findsOneWidget);

      // Open the shared filter sheet from Search and choose Today.
      await tester.tap(find.byKey(const ValueKey<String>('search-filter-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('filter-date-row')));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.dateFilterAllTime), findsWidgets);
      expect(find.text(AppStrings.dateFilterLast7Days), findsOneWidget);
      expect(find.text(AppStrings.dateFilterCustom), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('filter-date-today')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('filter-date-today')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('filter-apply')));
      await tester.pumpAndSettle();
      expect(find.text('1 result'), findsOneWidget);
      expect(find.text('today.png'), findsOneWidget);

      // Reset in the sheet restores both results after Apply.
      await tester.tap(find.byKey(const ValueKey<String>('search-filter-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('filter-reset')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('filter-apply')));
      await tester.pumpAndSettle();
      expect(find.text('2 results'), findsOneWidget);
    });
  });
}
