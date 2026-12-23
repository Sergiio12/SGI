// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/core/safe_error_fallback.dart';

void main() {
  testWidgets('shows a localized generic message and reference only',
      (tester) async {
    const privateExceptionText = 'PRIVATE_SENTINEL_do_not_render';
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SafeErrorFallback(reportId: 'E-0001'),
        ),
      ),
    );

    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.text('Reference: E-0001'), findsOneWidget);
    expect(find.textContaining(privateExceptionText), findsNothing);
    expect(find.textContaining('Exception:'), findsNothing);
  });
}
