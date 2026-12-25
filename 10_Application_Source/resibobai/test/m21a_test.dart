import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/core/utils/category_rules.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/data/services/categorizer.dart';
import 'package:resibobai/data/services/resibo_database.dart';

import 'support/fake_repository.dart';

Screenshot _shot(int id, {required int categoryId, bool favorite = false}) =>
    Screenshot(
      id: id,
      imagePath: 'images/shot_$id.png',
      originalFilename: 'shot_$id.png',
      categoryId: categoryId,
      categorySource: CategorySource.manual,
      ocrText: 'recognized text $id',
      searchText: 'recognized text $id',
      ocrStatus: OcrStatus.recognized,
      ocrErrorCode: null,
      ocrAttempts: 1,
      importedAt: DateTime.utc(2026, 2, 1, 8, id),
      updatedAt: DateTime.utc(2026, 2, 1, 8, id),
      fileSizeBytes: 100,
      lifecycleStatus: LifecycleStatus.ready,
      searchFilename: normalizeFilename('shot_$id.png'),
      isFavorite: favorite,
    );

void main() {
  test('schema v10 and dictionary rules only cover retained built-ins', () {
    expect(ResiboDatabase.schemaVersion, 10);
    final CategoryRuleSet rules = CategoryRuleSet.fromJsonString(
      File('assets/keywords/KEYWORD_DICTIONARY.json').readAsStringSync(),
    );
    final Map<String, dynamic> decoded =
        jsonDecode(
              File('assets/keywords/KEYWORD_DICTIONARY.json')
                  .readAsStringSync(),
            )
            as Map<String, dynamic>;
    final List<String> ruleNames = (decoded['rules'] as Map<String, dynamic>)
        .keys
        .toList();
    expect(
      ruleNames.toSet(),
      Category.seeds
          .where((Category c) => c.id != Category.othersId)
          .map((Category c) => c.name)
          .toSet(),
    );
    for (final String removed in <String>[
      'Inspiration',
      'Memes',
      'Food & Drinks',
      'Places & Travel',
    ]) {
      expect(ruleNames, isNot(contains(removed)));
      expect(
        rules.categorize(normalizeText(removed)).categoryId,
        Category.othersId,
      );
    }
  });

  test('removed names can be recreated as custom categories only', () async {
    final FakeScreenshotRepository repo = FakeScreenshotRepository();
    final List<Category> builtIns = await repo.categories();
    expect(builtIns.length, 8);
    for (final String removed in <String>[
      'Inspiration',
      'Memes',
      'Food & Drinks',
      'Places & Travel',
    ]) {
      expect(builtIns.any((Category c) => c.name == removed), isFalse);
      final Category custom = await repo.createCategory(removed);
      expect(custom.isBuiltIn, isFalse);
      expect(custom.id, greaterThanOrEqualTo(100));
      expect(custom.name, removed);
      expect(validateCategoryName(removed), isNull);
    }
    // Case-insensitive duplicates of a recreated custom name are rejected.
    expect(() => repo.createCategory('memes'), throwsA(isA<StateError>()));
  });

  test('removed built-in IDs are never valid category references', () async {
    final FakeScreenshotRepository repo = FakeScreenshotRepository();
    final List<Category> categories = await repo.categories();
    final Set<int> ids = categories.map((Category c) => c.id).toSet();
    for (final int removedId in Category.removedBuiltInIds) {
      expect(ids, isNot(contains(removedId)));
    }
    expect(ids, containsAll(Category.seeds.map((Category c) => c.id)));
    // Custom category deletion still moves rows to Others and keeps metadata.
    final Category custom = await repo.createCategory('Memories');
    repo.addForTest(
      _shot(1, categoryId: custom.id, favorite: true),
    );
    expect(await repo.deleteCategory(custom.id), 1);
    final Screenshot moved = (await repo.getById(1))!;
    expect(moved.categoryId, Category.othersId);
    expect(moved.categorySource, CategorySource.manual);
    expect(moved.isFavorite, isTrue);
    expect(moved.ocrText, 'recognized text 1');
  });
}
