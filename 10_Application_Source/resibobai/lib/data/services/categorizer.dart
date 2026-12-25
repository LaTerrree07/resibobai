import 'dart:convert';

import '../../core/utils/text_normalizer.dart';
import '../models/settings_models.dart';

/// Result of rule-based categorization: the chosen category id and the
/// non-zero scores per category id. Scores are rule sums, not probabilities.
class CategoryMatchResult {
  const CategoryMatchResult({required this.categoryId, required this.scores});

  final int categoryId;
  final Map<int, int> scores;
}

class _Rule {
  const _Rule(this.weight, this.pattern);

  final int weight;
  final RegExp pattern;
}

class _CategoryRules {
  const _CategoryRules(this.categoryId, this.rules);

  final int categoryId;
  final List<_Rule> rules;
}

/// Weighted keyword rules loaded from the approved KEYWORD_DICTIONARY.json.
/// Matching is literal whole-word/whole-phrase with Unicode-aware letter and
/// number boundaries on normalized text. Each rule counts once per category.
class CategoryRuleSet {
  CategoryRuleSet._(
    this.minimumScore,
    this.minimumLead,
    this.fallbackCategoryId,
    this._rules,
  );

  final int minimumScore;
  final int minimumLead;
  final int fallbackCategoryId;
  final List<_CategoryRules> _rules;

  factory CategoryRuleSet.fromJsonString(String source) {
    final Object? decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Category dictionary must be a JSON object');
    }
    final int minimumScore = (decoded['minimum_score'] as num).toInt();
    final int minimumLead = (decoded['minimum_lead'] as num).toInt();
    final String fallbackName = decoded['fallback'] as String;
    final int fallbackId = _categoryIdForName(fallbackName);
    final Map<String, dynamic> rawRules =
        (decoded['rules'] as Map).cast<String, dynamic>();
    final List<_CategoryRules> compiled = <_CategoryRules>[];
    for (final MapEntry<String, dynamic> entry in rawRules.entries) {
      final int categoryId = _categoryIdForName(entry.key);
      final Map<String, dynamic> phrases =
          (entry.value as Map).cast<String, dynamic>();
      final List<_Rule> rules = <_Rule>[];
      for (final MapEntry<String, dynamic> phraseEntry in phrases.entries) {
        rules.add(
          _Rule(
            (phraseEntry.value as num).toInt(),
            _wholeWordPattern(normalizeText(phraseEntry.key)),
          ),
        );
      }
      compiled.add(_CategoryRules(categoryId, rules));
    }
    return CategoryRuleSet._(
      minimumScore,
      minimumLead,
      fallbackId,
      compiled,
    );
  }

  static int _categoryIdForName(String name) {
    for (final Category category in Category.seeds) {
      if (category.name == name) return category.id;
    }
    throw FormatException('Unknown category name in dictionary: $name');
  }

  static RegExp _wholeWordPattern(String phrase) {
    return RegExp(
      '(?<![\\p{L}\\p{N}])${RegExp.escape(phrase)}(?![\\p{L}\\p{N}])',
      unicode: true,
      caseSensitive: false,
    );
  }

  /// Classifies normalized text. Empty text, ties, insufficient scores or a
  /// lead below [minimumLead] return the Others fallback.
  CategoryMatchResult categorize(String normalizedText) {
    final String text = normalizedText.trim();
    if (text.isEmpty) {
      return CategoryMatchResult(
        categoryId: fallbackCategoryId,
        scores: const <int, int>{},
      );
    }
    final Map<int, int> scores = <int, int>{};
    for (final _CategoryRules category in _rules) {
      int score = 0;
      for (final _Rule rule in category.rules) {
        if (rule.pattern.hasMatch(text)) score += rule.weight;
      }
      if (score > 0) scores[category.categoryId] = score;
    }
    int bestId = fallbackCategoryId;
    int bestScore = 0;
    int runnerUp = 0;
    bool tiedAtTop = false;
    for (final MapEntry<int, int> entry in scores.entries) {
      final int score = entry.value;
      if (score > bestScore) {
        runnerUp = bestScore;
        bestScore = score;
        bestId = entry.key;
        tiedAtTop = false;
      } else if (score == bestScore && score > 0) {
        tiedAtTop = true;
      } else if (score > runnerUp) {
        runnerUp = score;
      }
    }
    if (tiedAtTop ||
        bestScore < minimumScore ||
        bestScore - runnerUp < minimumLead) {
      return CategoryMatchResult(
        categoryId: fallbackCategoryId,
        scores: scores,
      );
    }
    return CategoryMatchResult(categoryId: bestId, scores: scores);
  }
}
