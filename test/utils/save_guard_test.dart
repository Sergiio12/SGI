// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/utils/save_guard.dart';

/// The single choke point behind "a failed read never turns into a
/// destructive save": every provider that persists its collection whole asks
/// here before writing.
void main() {
  group('maySave', () {
    test('allows the save once the collection was read', () async {
      expect(await maySave(who: 'TestProvider', isLoaded: true), isTrue);
    });

    test('refuses the save while the collection was never read', () async {
      expect(await maySave(who: 'TestProvider', isLoaded: false), isFalse);
    });
  });
}
