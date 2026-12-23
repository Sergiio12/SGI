// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/utils/external_launcher.dart';

void main() {
  group('external launcher scheme allowlist', () {
    test('accepts web and mail links', () {
      expect(isAllowedExternalUri(Uri.parse('https://example.com/a')), isTrue);
      expect(isAllowedExternalUri(Uri.parse('http://example.com')), isTrue);
      expect(isAllowedExternalUri(Uri.parse('mailto:a@example.com')), isTrue);
    });

    test('rejects local, intent and script schemes', () {
      expect(isAllowedExternalUri(Uri.parse('file:///etc/passwd')), isFalse);
      expect(
        isAllowedExternalUri(
          Uri.parse('intent://scan/#Intent;scheme=zxing;end'),
        ),
        isFalse,
      );
      expect(
        isAllowedExternalUri(Uri.parse('javascript:alert(1)')),
        isFalse,
      );
      expect(isAllowedExternalUri(Uri.parse('content://media/1')), isFalse);
    });
  });
}
