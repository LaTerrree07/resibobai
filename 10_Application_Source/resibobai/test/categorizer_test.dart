import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/data/services/categorizer.dart';

String _readDictionarySource() {
  final File file = File(
    '../../04_Architecture_and_Database/KEYWORD_DICTIONARY.json',
  );
  return file.readAsStringSync();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CategoryRuleSet rules;

  setUpAll(() {
    rules = CategoryRuleSet.fromJsonString(_readDictionarySource());
  });

  test('bundled asset matches the approved KEYWORD_DICTIONARY.json', () async {
    final String asset = await rootBundle.loadString(
      'assets/keywords/KEYWORD_DICTIONARY.json',
    );
    expect(
      jsonDecode(asset),
      jsonDecode(_readDictionarySource()),
    );
  });

  test('dictionary thresholds and weights are read as specified', () {
    expect(rules.minimumScore, 4);
    expect(rules.minimumLead, 2);
    expect(rules.fallbackCategoryId, Category.othersId);
  });

  test('sums exact rule weights for a receipt', () {
    final CategoryMatchResult result = rules.categorize(
      normalizeText(
        'Sample Payment\nGCash\nTransaction successful\nAmount: ₱85.00\n'
        'Reference number: TEST-000001\nPayment recorded',
      ),
    );
    expect(result.categoryId, Category.receiptsId);
    expect(result.scores[Category.receiptsId], 16);
  });

  test('matches whole words and phrases only', () {
    expect(
      rules.categorize(normalizeText('repayment plan')).categoryId,
      Category.othersId,
    );
    expect(rules.categorize(normalizeText('repayment plan')).scores, isEmpty);
    expect(
      rules.categorize(normalizeText('payment received')).scores[
          Category.receiptsId],
      2,
    );
    // to-do phrase matches; "todo" without the hyphen does not.
    expect(
      rules.categorize(normalizeText('my to-do list')).scores[
          Category.notesId],
      4,
    );
    expect(
      rules.categorize(normalizeText('todo list')).scores,
      isEmpty,
    );
    // Unicode-aware boundary: accented letters are word characters.
    expect(
      rules.categorize(normalizeText('péayment')).scores,
      isEmpty,
    );
    expect(
      rules.categorize(normalizeText('(payment)')).scores[Category.receiptsId],
      2,
    );
  });

  test('counts each rule once even when the term repeats', () {
    final CategoryMatchResult repeated = rules.categorize(
      normalizeText('assignment assignment assignment'),
    );
    expect(repeated.scores[Category.workStudyId], 3);
    expect(repeated.categoryId, Category.othersId);

    final CategoryMatchResult enough = rules.categorize(
      normalizeText('assignment deadline lecture assignment'),
    );
    expect(enough.scores[Category.workStudyId], 9);
    expect(enough.categoryId, Category.workStudyId);
  });

  test('mixed chat and payment evidence falls back to Others', () {
    final CategoryMatchResult result = rules.categorize(
      normalizeText('GCash payment\nMessage delivered'),
    );
    expect(result.scores[Category.receiptsId], 5);
    expect(result.scores[Category.chatsId], 5);
    expect(result.categoryId, Category.othersId);
  });

  test('ties and insufficient lead fall back to Others', () {
    final CategoryMatchResult tie = rules.categorize(
      normalizeText('gcash payment checklist notes'),
    );
    expect(tie.scores[Category.receiptsId], 5);
    expect(tie.scores[Category.notesId], 5);
    expect(tie.categoryId, Category.othersId);

    final CategoryMatchResult lowLead = rules.categorize(
      normalizeText('gcash payment message reply'),
    );
    expect(lowLead.scores[Category.receiptsId], 5);
    expect(lowLead.scores[Category.chatsId], 4);
    expect(lowLead.categoryId, Category.othersId);
  });

  test('minimum score and minimum lead are both required', () {
    expect(
      rules.categorize(normalizeText('message')).categoryId,
      Category.othersId,
    );
    expect(
      rules.categorize(normalizeText('reference number message')).categoryId,
      Category.receiptsId, // 4 vs 2, lead 2, score 4.
    );
    // Removed built-in categories have no automatic rules; text falls back.
    expect(
      rules.categorize(normalizeText('meme pov relatable')).categoryId,
      Category.othersId,
    );
    expect(
      rules.categorize(normalizeText('when you open the app')).categoryId,
      Category.othersId, // 2 < 4.
    );
  });

  test('empty and whitespace text fall back to Others', () {
    expect(rules.categorize('').categoryId, Category.othersId);
    expect(rules.categorize('   ').categoryId, Category.othersId);
  });

  test('fixture manifest reference texts match expected categories', () {
    final File manifestFile = File(
      '../../07_Testing_and_QA/SYNTHETIC_TEST_DATA/manifest.json',
    );
    final List<dynamic> manifest =
        jsonDecode(manifestFile.readAsStringSync()) as List<dynamic>;
    expect(manifest, isNotEmpty);
    for (final dynamic raw in manifest) {
      final Map<String, dynamic> entry = raw as Map<String, dynamic>;
      final String expectedName = entry['expected_rule_category'] as String;
      final String text = (entry['reference_text'] as String?) ?? '';
      final int expectedId = Category.seeds
          .firstWhere((c) => c.name == expectedName)
          .id;
      final CategoryMatchResult result = rules.categorize(normalizeText(text));
      expect(
        result.categoryId,
        expectedId,
        reason: 'Reference label for ${entry['file']} should classify as '
            '$expectedName.',
      );
    }
  });
}
