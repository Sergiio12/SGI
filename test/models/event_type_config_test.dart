// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/event.dart';
import 'package:second_brain/models/event_type_config.dart';

void main() {
  test('every built-in event icon resolves from the constant catalogue', () {
    for (final type in EventType.values) {
      final config = EventTypeConfig.fromBuiltIn(type);
      expect(
        config.resolvedIcon.codePoint,
        config.iconCodePoint,
        reason: '${type.name} stores a code point outside iconChoices',
      );
    }
  });

  test('an unknown stored code point falls back to a constant icon', () {
    expect(
      EventTypeConfig.iconForCodePoint(123456),
      Icons.event_rounded,
    );
  });

  test('the constant catalogue has no duplicates', () {
    final codePoints = EventTypeConfig.iconChoices
        .map((icon) => icon.codePoint)
        .toSet();
    expect(codePoints, hasLength(EventTypeConfig.iconChoices.length));
  });
}
