// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundles font license, notice and legal documents as assets', () async {
    for (final asset in [
      'assets/fonts/OFL.txt',
      'NOTICE',
      'docs/PRIVACY_POLICY.md',
      'docs/PRIVACY_POLICY_EN.md',
      'docs/LEGAL_NOTICE.md',
      'docs/LEGAL_NOTICE_EN.md',
      'docs/EULA_BINARIOS.md',
      'docs/EULA_BINARIOS_EN.md',
    ]) {
      final text = await rootBundle.loadString(asset);
      expect(text.trim(), isNotEmpty, reason: asset);
    }
    final ofl = await rootBundle.loadString('assets/fonts/OFL.txt');
    expect(ofl, contains('SIL Open Font License'));
  });
}
