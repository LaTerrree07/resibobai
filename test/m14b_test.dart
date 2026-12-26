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

  group('Approved built-in categories (M21-A)', () {
    test('eight stable IDs, order and Others last', () {
      expect(Category.seeds.length, 8);
      expect(Category.nameForId(Category.chatsId), 'Chats');
      expect(Category.nameForId(Category.receiptsId), 'Receipts');
      expect(Category.nameForId(Category.workStudyId), 'Work & Study');
      expect(Category.nameForId(Category.notesId), 'Notes');
      expect(Category.nameForId(Category.gamingId), 'Gaming');
      expect(Category.nameForId(Category.shoppingId), 'Shopping');
      expect(Category.nameForId(Category.socialMediaId), 'Social Media');
      expect(Category.nameForId(Category.othersId), 'Others');
      expect(Category.seeds.last.id, Category.othersId);
      expect(Category.seeds.every((c) => c.isBuiltIn), isTrue);
      expect(Category.removedBuiltInIds, <int>[5, 7, 10, 12]);
    });

    test('retained dictionary rules classify clear examples', () {
      int idOf(String text) => rules.categorize(normalizeText(text)).categoryId;
      expect(
        idOf('Achievement unlocked\nRanked match'),
        Category.gamingId,
      );
      expect(idOf('Add to cart\nWishlist'), Category.shoppingId);
      expect(idOf('Follow request\nStory views'), Category.socialMediaId);
      expect(
        idOf('Assignment\nLecture\nDeadline'),
        Category.workStudyId,
      );
    });

    test('removed category rules no longer classify text', () {
      int idOf(String text) => rules.categorize(normalizeText(text)).categoryId;
      expect(idOf('Boarding pass\nHotel booking\nItinerary'), Category.othersId);
      expect(idOf('Recipe\nIngredients'), Category.othersId);
      expect(idOf('Mood board\nColor palette'), Category.othersId);
      expect(idOf('meme pov relatable'), Category.othersId);
      expect(rules.categorize(normalizeText('Meme\nPOV')).scores, isEmpty);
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
      // Removed travel rules no longer compete, so the chat rules win.
      expect(idOf('Message delivered\nResort\nDestination'), Category.chatsId);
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
      expect(find.text('Gaming (0)'), findsOneWidget);
      expect(find.text('Places & Travel (0)'), findsNothing);
      expect(find.text('Others (0)'), findsNothing);
      expect(find.text(AppStrings.viewAllCategories), findsOneWidget);

      await tester.ensureVisible(find.text(AppStrings.viewAllCategories));
      await tester.tap(find.text(AppStrings.viewAllCategories));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.allCategoriesTitle), findsWidgets);
      expect(find.text('Social Media'), findsOneWidget);
      expect(find.text('Inspiration'), findsNothing);
      expect(find.text('Others'), findsWidgets);

      await tester.tap(find.text('Gaming'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.libraryTitle), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
