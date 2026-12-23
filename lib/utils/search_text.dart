// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

/// Lowercases and folds common diacritics so a search for `cancion` also
/// matches `canción`, `CANCIÓN` or `cancion`.
///
/// The folded form is only used for matching. Titles, snippets and records
/// keep their original spelling.
String normalizeSearchText(String text, {bool stripPunctuation = false}) {
  final lower = text.toLowerCase();
  // Most text has no diacritics. Return the lowercased string directly instead
  // of allocating a new String for every character.
  var folded = lower;
  if (_needsFolding.hasMatch(lower)) {
    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      buffer.write(_foldedRunes[rune] ?? String.fromCharCode(rune));
    }
    folded = buffer.toString();
  }
  if (!stripPunctuation) return folded;
  return folded.replaceAll(_nonAlphanumeric, ' ').trim();
}

final RegExp _needsFolding = RegExp(r'[\u00c0-\u024f]');
final RegExp _nonAlphanumeric = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

const Map<int, String> _foldedRunes = {
  0x00E1: 'a', // á
  0x00E0: 'a', // à
  0x00E4: 'a', // ä
  0x00E2: 'a', // â
  0x00E3: 'a', // ã
  0x00E5: 'a', // å
  0x00E9: 'e', // é
  0x00E8: 'e', // è
  0x00EB: 'e', // ë
  0x00EA: 'e', // ê
  0x00ED: 'i', // í
  0x00EC: 'i', // ì
  0x00EF: 'i', // ï
  0x00EE: 'i', // î
  0x00F3: 'o', // ó
  0x00F2: 'o', // ò
  0x00F6: 'o', // ö
  0x00F4: 'o', // ô
  0x00F5: 'o', // õ
  0x00FA: 'u', // ú
  0x00F9: 'u', // ù
  0x00FC: 'u', // ü
  0x00FB: 'u', // û
  0x00F1: 'n', // ñ
  0x00E7: 'c', // ç
  0x00FD: 'y', // ý
  0x00FF: 'y', // ÿ
  0x00F8: 'o', // ø
  0x00E6: 'ae', // æ
  0x0153: 'oe', // œ
  0x00DF: 'ss', // ß
  0x0142: 'l', // ł
};

/// Extracts the readable text from a Quill Delta JSON document.
///
/// Diary entries store rich text as a JSON list of operations. Indexing that
/// JSON directly makes searches match keys such as `insert` and shows JSON
/// fragments in result snippets. Legacy plain-text entries are returned as-is.
String plainTextFromRichContent(String content) {
  if (content.isEmpty) return '';
  try {
    final decoded = jsonDecode(content);
    if (decoded is List) {
      final buffer = StringBuffer();
      for (final operation in decoded) {
        if (operation is Map && operation['insert'] is String) {
          buffer.write(operation['insert']);
        }
      }
      return buffer.toString().trim();
    }
  } catch (_) {
    // Not a Delta document: fall through to the plain-text value.
  }
  return content.trim();
}
