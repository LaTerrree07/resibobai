import 'text_normalizer.dart';

/// A highlight range in snippet coordinates `[start, end)`.
class SnippetHighlight {
  const SnippetHighlight(this.start, this.end);

  final int start;
  final int end;
}

/// Actual text excerpt with only true match highlights. When the
/// normalized-to-original mapping is unreliable, [highlights] is empty and
/// the excerpt is shown unhighlighted.
class SearchSnippet {
  const SearchSnippet({
    required this.text,
    required this.highlights,
    this.truncatedStart = false,
    this.truncatedEnd = false,
  });

  final String text;
  final List<SnippetHighlight> highlights;
  final bool truncatedStart;
  final bool truncatedEnd;
}

/// Normalized text with a mapping back to original UTF-16 indices.
class _MappedText {
  const _MappedText(this.text, this.starts, this.ends);

  final String text;
  final List<int> starts;
  final List<int> ends;
}

/// Builds normalized text (lowercase, collapsed whitespace, trimmed) together
/// with original index ranges. Returns null when lowering changes length or
/// the result does not equal [normalizeText], so highlights stay truthful.
_MappedText? _mapNormalized(String original) {
  final StringBuffer buffer = StringBuffer();
  final List<int> starts = <int>[];
  final List<int> ends = <int>[];
  bool pendingSpace = false;
  for (int i = 0; i < original.length; i++) {
    final String char = original[i];
    final String lower = char.toLowerCase();
    if (lower.length != 1) return null;
    if (RegExp(r'\s').hasMatch(lower)) {
      pendingSpace = buffer.isNotEmpty;
      continue;
    }
    if (pendingSpace) {
      if (buffer.isNotEmpty) {
        buffer.write(' ');
        starts.add(i - 1);
        ends.add(i);
      }
      pendingSpace = false;
    }
    buffer.write(lower);
    starts.add(i);
    ends.add(i + 1);
  }
  final String text = buffer.toString();
  if (text != normalizeText(original)) return null;
  return _MappedText(text, starts, ends);
}

const int _snippetMaxLength = 160;

/// Builds a snippet from [original] around the first literal match of the
/// already-normalized [normalizedQuery]. Returns an empty snippet when
/// [normalizedQuery] is empty.
SearchSnippet buildSearchSnippet(String original, String normalizedQuery) {
  final String query = normalizedQuery.trim();
  if (query.isEmpty) {
    return const SearchSnippet(text: '', highlights: <SnippetHighlight>[]);
  }
  final _MappedText? mapped = _mapNormalized(original);
  if (mapped == null) {
    // Unreliable mapping: show relevant unhighlighted context.
    final String collapsed = original.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (collapsed.length <= _snippetMaxLength) {
      return SearchSnippet(
        text: collapsed,
        highlights: const <SnippetHighlight>[],
      );
    }
    return SearchSnippet(
      text: collapsed.substring(0, _snippetMaxLength),
      highlights: const <SnippetHighlight>[],
      truncatedEnd: true,
    );
  }
  // All original-index highlight ranges for matches inside this field.
  final List<SnippetHighlight> all = <SnippetHighlight>[];
  int searchFrom = 0;
  while (true) {
    final int index = mapped.text.indexOf(query, searchFrom);
    if (index < 0) break;
    final int end = index + query.length;
    all.add(
      SnippetHighlight(mapped.starts[index], mapped.ends[end - 1]),
    );
    searchFrom = end;
  }
  if (all.isEmpty) {
    final String collapsed = original.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (collapsed.length <= _snippetMaxLength) {
      return SearchSnippet(
        text: collapsed,
        highlights: const <SnippetHighlight>[],
      );
    }
    return SearchSnippet(
      text: collapsed.substring(0, _snippetMaxLength),
      highlights: const <SnippetHighlight>[],
      truncatedEnd: true,
    );
  }
  // Window the original text around the first match.
  final SnippetHighlight first = all.first;
  int windowStart = first.start - 60;
  if (windowStart < 0) windowStart = 0;
  int windowEnd = first.end + 100;
  if (windowEnd > original.length) windowEnd = original.length;
  if (windowEnd - windowStart > _snippetMaxLength) {
    windowEnd = windowStart + _snippetMaxLength;
    if (windowEnd > original.length) windowEnd = original.length;
    windowStart = windowEnd - _snippetMaxLength;
    if (windowStart < 0) windowStart = 0;
  }
  // Avoid starting or ending with a partial whitespace run for readability.
  String text = original.substring(windowStart, windowEnd).trim();
  int trimmedStart = windowStart;
  int trimmedEnd = windowEnd;
  while (trimmedStart < trimmedEnd &&
      RegExp(r'\s').hasMatch(original[trimmedStart])) {
    trimmedStart++;
  }
  while (trimmedEnd > trimmedStart &&
      RegExp(r'\s').hasMatch(original[trimmedEnd - 1])) {
    trimmedEnd--;
  }
  text = original.substring(trimmedStart, trimmedEnd);
  final List<SnippetHighlight> highlights = <SnippetHighlight>[];
  for (final SnippetHighlight range in all) {
    if (range.end <= trimmedStart || range.start >= trimmedEnd) continue;
    final int start = (range.start < trimmedStart ? trimmedStart : range.start) -
        trimmedStart;
    final int end = (range.end > trimmedEnd ? trimmedEnd : range.end) -
        trimmedStart;
    if (end > start) highlights.add(SnippetHighlight(start, end));
  }
  return SearchSnippet(
    text: text,
    highlights: highlights,
    truncatedStart: trimmedStart > 0,
    truncatedEnd: trimmedEnd < original.length,
  );
}
