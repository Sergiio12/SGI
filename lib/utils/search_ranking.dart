// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'search_text.dart' as search_text;

/// Lowercase, accent-free, punctuation-free text for catalogue comparisons.
String normalizeSearchText(String value) =>
    search_text.normalizeSearchText(value, stripPunctuation: true);

/// Relevance of [title] for [query]. Lower is better:
/// 0 exact, 1 prefix, 2 contained, 3 all tokens, 4 unrelated.
int searchRelevance(String query, String title) {
  final normalizedQuery = normalizeSearchText(query);
  final normalizedTitle = normalizeSearchText(title);
  if (normalizedQuery.isEmpty) return 3;
  if (normalizedTitle == normalizedQuery) return 0;
  if (normalizedTitle.startsWith(normalizedQuery)) return 1;
  if (normalizedTitle.contains(normalizedQuery)) return 2;

  final titleTokens = normalizedTitle.split(' ').toSet();
  final queryTokens = normalizedQuery.split(' ');
  if (queryTokens.every(titleTokens.contains)) return 3;
  return 4;
}

/// Removes duplicate entries while keeping the first (usually the provider's
/// richest) occurrence of each identity.
List<T> dedupeSearchResults<T>(
  Iterable<T> items, {
  required String Function(T) identityOf,
}) {
  final seen = <String>{};
  final unique = <T>[];
  for (final item in items) {
    if (seen.add(identityOf(item))) unique.add(item);
  }
  return unique;
}

/// Stable relevance sort: exact matches first, then prefixes, then anything
/// that contains the query, then token matches. Ties keep the provider order.
List<T> rankSearchResults<T>(
  Iterable<T> items, {
  required String query,
  required String Function(T) titleOf,
}) {
  final ranked = <({T item, int score, int index})>[];
  var index = 0;
  for (final item in items) {
    ranked.add((
      item: item,
      score: searchRelevance(query, titleOf(item)),
      index: index++,
    ));
  }
  ranked.sort((a, b) {
    final byScore = a.score.compareTo(b.score);
    return byScore != 0 ? byScore : a.index.compareTo(b.index);
  });
  return [for (final entry in ranked) entry.item];
}
