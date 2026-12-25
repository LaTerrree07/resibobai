import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/app/search_view_model.dart';
import 'package:resibobai/app/settings_controller.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/recent_search.dart';
import 'package:resibobai/data/models/screenshot.dart';

import 'support/fake_repository.dart';
import 'support/fake_search_history.dart';
import 'support/test_app.dart';

Screenshot _shot(int id, String ocr) => Screenshot(
  id: id,
  imagePath: 'images/$id.png',
  originalFilename: 'image_$id.png',
  categoryId: 6,
  categorySource: CategorySource.automatic,
  ocrText: ocr,
  searchText: ocr.toLowerCase(),
  ocrStatus: OcrStatus.recognized,
  ocrErrorCode: null,
  ocrAttempts: 1,
  importedAt: DateTime.utc(2026, 2, 1, 8, id),
  updatedAt: DateTime.utc(2026, 2, 1, 8, id),
  fileSizeBytes: 10,
  lifecycleStatus: LifecycleStatus.ready,
  searchFilename: 'image_$id.png',
);

void main() {
  group('Search history settings', () {
    test('history is disabled by default and off persists nothing', () async {
      final FakeSettingsRepository repo = FakeSettingsRepository();
      final FakeSearchHistoryRepository history = FakeSearchHistoryRepository();
      final SettingsController settings = SettingsController(
        repo,
        searchHistory: history,
      );
      await settings.load();
      expect(settings.searchHistoryEnabled, isFalse);
      expect(repo.values.containsKey(AppStrings.keySearchHistoryEnabled), isFalse);
    });

    test('enabling persists true and disabling persists false and clears', () async {
      final FakeSettingsRepository repo = FakeSettingsRepository();
      final FakeSearchHistoryRepository history = FakeSearchHistoryRepository();
      final SettingsController settings = SettingsController(
        repo,
        searchHistory: history,
      );
      await settings.load();
      await settings.setSearchHistoryEnabled(true);
      expect(settings.searchHistoryEnabled, isTrue);
      expect(repo.values[AppStrings.keySearchHistoryEnabled], 'true');
      await history.recordSearch(
        displayQuery: 'receipt',
        queryKey: 'receipt',
        usedAt: DateTime.utc(2026, 2, 1),
      );
      await settings.setSearchHistoryEnabled(false);
      expect(settings.searchHistoryEnabled, isFalse);
      expect(repo.values[AppStrings.keySearchHistoryEnabled], 'false');
      expect(history.entries, isEmpty);

      final SettingsController reloaded = SettingsController(
        repo,
        searchHistory: history,
      );
      await reloaded.load();
      expect(reloaded.searchHistoryEnabled, isFalse);
    });

    test('stored enabled preference loads as enabled', () async {
      final SettingsController settings = SettingsController(
        FakeSettingsRepository(<String, String>{
          AppStrings.keySearchHistoryEnabled: 'true',
        }),
        searchHistory: FakeSearchHistoryRepository(),
      );
      await settings.load();
      expect(settings.searchHistoryEnabled, isTrue);
    });
  });

  group('Recent searches store', () {
    test('deduplicates, keeps newest first and caps at 20', () async {
      final FakeSearchHistoryRepository history = FakeSearchHistoryRepository();
      for (int i = 1; i <= 21; i++) {
        await history.recordSearch(
          displayQuery: 'query $i',
          queryKey: 'query $i',
          usedAt: DateTime.utc(2026, 2, 1, 0, i),
        );
      }
      List<RecentSearch> rows = await history.recentSearches();
      expect(rows.length, 20);
      expect(rows.first.displayQuery, 'query 21');
      expect(rows.any((RecentSearch r) => r.queryKey == 'query 1'), isFalse);

      await history.recordSearch(
        displayQuery: 'QUERY 10',
        queryKey: 'query 10',
        usedAt: DateTime.utc(2026, 2, 2),
      );
      rows = await history.recentSearches();
      expect(rows.length, 20);
      expect(rows.first.displayQuery, 'QUERY 10');
      expect(rows.where((RecentSearch r) => r.queryKey == 'query 10').length, 1);
    });
  });

  group('SearchViewModel history', () {
    late FakeSettingsRepository settingsRepo;
    late SettingsController settings;
    late FakeSearchHistoryRepository history;
    late FakeScreenshotRepository repo;

    setUp(() async {
      settingsRepo = FakeSettingsRepository();
      history = FakeSearchHistoryRepository();
      settings = SettingsController(settingsRepo, searchHistory: history);
      await settings.load();
      repo = FakeScreenshotRepository(
        initial: <Screenshot>[_shot(1, 'payment receipt'), _shot(2, 'grocery list')],
      );
    });

    test('typing is not recorded; submitted searches are recorded', () async {
      await settings.setSearchHistoryEnabled(true);
      final SearchViewModel vm = SearchViewModel(
        repository: repo,
        settings: settings,
        searchHistory: history,
        debounce: Duration.zero,
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      vm.setQuery('pay');
      vm.setQuery('payment');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(history.entries, isEmpty);

      await vm.submitQuery('  Payment  ');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(history.entries.map((RecentSearch e) => e.displayQuery), <String>[
        'Payment',
      ]);
      expect(vm.normalizedQuery, normalizeText('Payment'));

      await vm.submitQuery('grocery');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.recentSearches.first.displayQuery, 'grocery');

      // Repeated search moves to the most recent position without duplicates.
      await vm.submitQuery('payment');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.recentSearches.map((RecentSearch e) => e.queryKey), <String>[
        'payment',
        'grocery',
      ]);

      // Removing one entry and clearing all work locally.
      await vm.removeRecentSearch(vm.recentSearches.first.id);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.recentSearches.map((RecentSearch e) => e.queryKey), <String>[
        'grocery',
      ]);
      await vm.clearRecentSearches();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.recentSearches, isEmpty);
      expect(history.entries, isEmpty);
      vm.dispose();
    });

    test('disabled history records nothing', () async {
      final SearchViewModel vm = SearchViewModel(
        repository: repo,
        settings: settings,
        searchHistory: history,
        debounce: Duration.zero,
      );
      await vm.submitQuery('payment');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(history.entries, isEmpty);
      expect(vm.recentSearches, isEmpty);
      vm.dispose();
    });

    test('disabling history clears visible recents', () async {
      await settings.setSearchHistoryEnabled(true);
      await history.recordSearch(
        displayQuery: 'payment',
        queryKey: 'payment',
        usedAt: DateTime.utc(2026, 2, 1),
      );
      final SearchViewModel vm = SearchViewModel(
        repository: repo,
        settings: settings,
        searchHistory: history,
        debounce: Duration.zero,
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.recentSearches, hasLength(1));
      await settings.setSearchHistoryEnabled(false);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.recentSearches, isEmpty);
      expect(history.entries, isEmpty);
      vm.dispose();
    });
  });

  group('Search history UI', () {
    testWidgets('shows recent searches, repeats, removes and clears', (
      tester,
    ) async {
      final FakeSearchHistoryRepository history = FakeSearchHistoryRepository();
      await history.recordSearch(
        displayQuery: 'payment',
        queryKey: 'payment',
        usedAt: DateTime.utc(2026, 2, 1, 1),
      );
      await history.recordSearch(
        displayQuery: 'grocery',
        queryKey: 'grocery',
        usedAt: DateTime.utc(2026, 2, 1, 2),
      );
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(1, 'payment receipt'),
          _shot(2, 'grocery list'),
        ],
      );
      final deps = await buildTestDependencies(
        screenshots: repo,
        searchHistory: history,
        extraSettings: <String, String>{
          AppStrings.keySearchHistoryEnabled: 'true',
        },
      );
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.recentSearches), findsOneWidget);
      expect(find.text('payment'), findsOneWidget);
      expect(find.text('grocery'), findsOneWidget);

      // Tap a recent query to search again.
      await tester.tap(find.text('grocery'));
      await tester.pumpAndSettle();
      expect(find.text('1 result'), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField).first).controller!.text, 'grocery');

      // Clear the query to return to the idle state; grocery is now first.
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.recentSearches), findsOneWidget);

      // Remove one entry.
      await tester.tap(
        find.byTooltip(AppStrings.removeRecentSearch).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('payment'), findsOneWidget);
      expect(find.text('grocery'), findsNothing);

      // Clear all.
      await tester.tap(find.text(AppStrings.clearAllRecentSearches));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.recentSearches), findsNothing);
      expect(history.entries, isEmpty);
    });

    testWidgets('disabled history shows no recent section', (tester) async {
      final FakeSearchHistoryRepository history = FakeSearchHistoryRepository();
      await history.recordSearch(
        displayQuery: 'payment',
        queryKey: 'payment',
        usedAt: DateTime.utc(2026, 2, 1),
      );
      final deps = await buildTestDependencies(searchHistory: history);
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.recentSearches), findsNothing);
      expect(find.text('payment'), findsNothing);
    });

    testWidgets('Settings toggle enables and disabling clears history', (
      tester,
    ) async {
      final FakeSearchHistoryRepository history = FakeSearchHistoryRepository();
      await history.recordSearch(
        displayQuery: 'payment',
        queryKey: 'payment',
        usedAt: DateTime.utc(2026, 2, 1),
      );
      final FakeSettingsRepository settingsRepo = FakeSettingsRepository(
        <String, String>{AppStrings.keyOnboardingCompleted: 'true'},
      );
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[_shot(1, 'payment receipt')],
      );
      final deps = await buildTestDependencies(
        screenshots: repo,
        searchHistory: history,
        settingsRepository: settingsRepo,
      );
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(AppStrings.settings));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text(AppStrings.searchHistory));
      await tester.pumpAndSettle();
      final Finder toggle = find.byType(Switch);
      expect(tester.widget<Switch>(toggle).value, isFalse);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(toggle).value, isTrue);
      expect(settingsRepo.values[AppStrings.keySearchHistoryEnabled], 'true');

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(toggle).value, isFalse);
      expect(settingsRepo.values[AppStrings.keySearchHistoryEnabled], 'false');
      expect(history.entries, isEmpty);
    });
  });
}
