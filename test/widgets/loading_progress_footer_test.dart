// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/widgets/loading_progress_footer.dart';

void main() {
  testWidgets('shows the real percentage and estimated time', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: BrainTheme.darkTheme,
        home: const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: LoadingProgressFooter(
              progress: 0.4,
              statusText: 'Cargando tareas',
              estimatedTime: '~3s',
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('40%'), findsOneWidget);
    expect(find.text('~3s'), findsOneWidget);
    expect(find.text('Cargando tareas'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
