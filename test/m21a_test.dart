import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/data/services/categorizer.dart';
import 'package:resibobai/data/services/resibo_database.dart';

import 'support/fake_repository.dart';

Screenshot _shot(
  int id, {
  required int categoryId,
  bool favorite = false,
  String legacyCategory = '',
}) => Screenshot(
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
  legacyCategory: legacyCategory,
  searchLegacyCategory: normalizeText(legacyCategory),
);

void main() {
  test('schema is v11+ and dictionary rules only cover retained built-ins', () {
    expect(ResiboDatabase.schemaVersion, greaterThanOrEqualTo(11));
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

  test('repository exposes only the eight built-in categories', () async {
    final FakeScreenshotRepository repo = FakeScreenshotRepository();
    final List<Category> categories = await repo.categories();
    expect(categories.length, 8);
    expect(categories.map((Category c) => c.id).toSet(), <int>{
      Category.chatsId,
      Category.receiptsId,
      Category.workStudyId,
      Category.notesId,
      Category.othersId,
      Category.gamingId,
      Category.shoppingId,
      Category.socialMediaId,
    });
    expect(categories.last.id, Category.othersId);
    final Set<int> ids = categories.map((Category c) => c.id).toSet();
    for (final int removedId in Category.removedBuiltInIds) {
      expect(ids, isNot(contains(removedId)));
    }
  });

  test('manual category correction and legacy category metadata are preserved',
      () async {
    final FakeScreenshotRepository repo = FakeScreenshotRepository();
    repo.addForTest(
      _shot(1, categoryId: Category.othersId, legacyCategory: 'Memories'),
    );
    final Screenshot row = (await repo.getById(1))!;
    expect(row.legacyCategory, 'Memories');
    expect(row.searchLegacyCategory, 'memories');
    // The former custom category name is searchable as legacy metadata.
    final List<Screenshot> matches = await repo.searchReady(
      normalizedQuery: 'memories',
      sort: LibrarySortOrder.newestFirst,
      limit: 30,
      offset: 0,
    );
    expect(matches.map((Screenshot s) => s.id), <int>[1]);
    expect(
      await repo.countSearchReady(normalizedQuery: 'memories'),
      1,
    );
    // Manual correction still works and keeps metadata.
    await repo.updateCategory(
      1,
      Category.receiptsId,
      manual: true,
      updatedAt: DateTime.utc(2026, 3, 1),
    );
    final Screenshot corrected = (await repo.getById(1))!;
    expect(corrected.categoryId, Category.receiptsId);
    expect(corrected.categorySource, CategorySource.manual);
    expect(corrected.legacyCategory, 'Memories');
    expect(corrected.ocrText, 'recognized text 1');
  });
}
