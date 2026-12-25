import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/data/services/categorizer.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

Screenshot _shot(int id, String name) => Screenshot(
  id: id,
  imagePath: 'images/$name',
  originalFilename: name,
  categoryId: Category.othersId,
  categorySource: CategorySource.automatic,
  ocrText: '',
  searchText: '',
  ocrStatus: OcrStatus.noText,
  ocrErrorCode: null,
  ocrAttempts: 1,
  importedAt: DateTime.utc(2026, 2, 1, 8, 30),
  updatedAt: DateTime.utc(2026, 2, 1, 8, 30),
  fileSizeBytes: 1024,
  lifecycleStatus: LifecycleStatus.ready,
  searchFilename: normalizeFilename(name),
);

void main() {
  final CategoryRuleSet rules = CategoryRuleSet.fromJsonString(
    File('assets/keywords/KEYWORD_DICTIONARY.json').readAsStringSync(),
  );

  group('Expanded built-in categories', () {
    test('stable IDs, order and Others last', () {
      expect(Category.seeds.length, 12);
      expect(Category.nameForId(Category.chatsId), 'Chats');
      expect(Category.nameForId(Category.othersId), 'Others');
      expect(Category.nameForId(Category.placesTravelId), 'Places & Travel');
      expect(Category.nameForId(Category.gamingId), 'Gaming');
      expect(Category.nameForId(Category.shoppingId), 'Shopping');
      expect(Category.nameForId(Category.foodDrinksId), 'Food & Drinks');
      expect(Category.nameForId(Category.socialMediaId), 'Social Media');
      expect(Category.nameForId(Category.inspirationId), 'Inspiration');
      expect(Category.seeds.last.id, Category.othersId);
      expect(Category.seeds.every((c) => c.isBuiltIn), isTrue);
    });

    test('new dictionary rules classify clear examples', () {
      int idOf(String text) => rules.categorize(normalizeText(text)).categoryId;
      expect(
        idOf('Boarding pass\nHotel booking\nItinerary'),
        Category.placesTravelId,
      );
      expect(
        idOf('Achievement unlocked\nRanked match'),
        Category.gamingId,
      );
      expect(idOf('Add to cart\nWishlist'), Category.shoppingId);
      expect(idOf('Recipe\nIngredients'), Category.foodDrinksId);
      expect(idOf('Follow request\nStory views'), Category.socialMediaId);
      expect(idOf('Mood board\nColor palette'), Category.inspirationId);
    });

    test('payment evidence wins and ambiguous text stays Others', () {
      int idOf(String text) => rules.categorize(normalizeText(text)).categoryId;
      expect(
        idOf(
          'Transaction successful\nReference number\nAmount\nPayment\n'
          'Add to cart',
        ),
        Category.receiptsId,
      );
      // Chat about a game: Chats 5 vs Gaming 4, lead below 2.
      expect(idOf('Message delivered\nGame over'), Category.othersId);
      // Travel conversation: Chats 5 vs Places 4, lead below 2.
      expect(
        idOf('Message delivered\nDestination\nResort'),
        Category.othersId,
      );
      expect(idOf(''), Category.othersId);
      expect(idOf('SYNTHETIC TEST FIXTURE'), Category.othersId);
    });
  });

  group('Home category shortcuts', () {
    testWidgets('shows six shortcuts and a View all categories sheet', (
      tester,
    ) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[_shot(1, 'one.png')],
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Chats (0)'), findsOneWidget);
      expect(find.text('Places & Travel (0)'), findsOneWidget);
      expect(find.text('Others (0)'), findsNothing);
      expect(find.text(AppStrings.viewAllCategories), findsOneWidget);

      await tester.ensureVisible(find.text(AppStrings.viewAllCategories));
      await tester.tap(find.text(AppStrings.viewAllCategories));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.allCategoriesTitle), findsWidgets);
      expect(find.text('Inspiration'), findsOneWidget);
      expect(find.text('Others'), findsWidgets);

      await tester.tap(find.text('Gaming'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.libraryTitle), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
