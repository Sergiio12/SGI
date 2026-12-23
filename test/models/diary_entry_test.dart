// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/diary_entry.dart';

void main() {
  DiaryEntry entry() => DiaryEntry(
    id: 'entry-1',
    title: 'A day',
    date: DateTime.utc(2026, 11, 17),
    mood: 'happy',
    rating: 4,
    createdAt: DateTime.utc(2026, 11, 17),
    updatedAt: DateTime.utc(2026, 11, 17),
  );

  test('copyWith can clear the mood explicitly', () {
    expect(entry().copyWith(clearMood: true).mood, isNull);
  });

  test('copyWith can clear the rating explicitly', () {
    expect(entry().copyWith(clearRating: true).rating, isNull);
  });

  test('copyWith still changes a mood and a rating', () {
    final changed = entry().copyWith(mood: 'calm', rating: 5);
    expect(changed.mood, 'calm');
    expect(changed.rating, 5);
  });

  test('copyWith without clear flags keeps existing metadata', () {
    final unchanged = entry().copyWith(title: 'Renamed');
    expect(unchanged.mood, 'happy');
    expect(unchanged.rating, 4);
  });
}
