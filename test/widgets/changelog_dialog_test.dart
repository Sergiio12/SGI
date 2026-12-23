// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/services/changelog_service.dart';
import 'package:second_brain/widgets/changelog_dialog.dart';

const List<ChangelogEntry> _entries = [
  ChangelogEntry(
    version: '2.1.15-beta',
    build: 1790509175,
    date: '2026-10-22',
    notes: [
      ChangelogNote(
        title: 'el buscador de películas vuelve a funcionar',
        details: 'El catálogo de iTunes ya no las sirve.',
        category: 'features',
      ),
      ChangelogNote(
        title: 'toda la app respeta el safe area',
        category: 'improvements',
      ),
      ChangelogNote(
        title: 'canales HTTP reforzados',
        details: 'Validación y cifrado de extremo a extremo.',
        category: 'security',
      ),
    ],
  ),
];

void main() {
  testWidgets('the modal shows the version and what the build brought', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        theme: BrainTheme.darkTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: ChangelogDialog(entries: _entries)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Novedades'), findsOneWidget);
    expect(find.textContaining('Versión 2.1.15-beta'), findsOneWidget);
    expect(find.text('Nuevas funciones'), findsOneWidget);
    expect(find.text('Mejoras y rendimiento'), findsOneWidget);
    expect(find.text('Seguridad y privacidad'), findsOneWidget);
    expect(
      find.text('el buscador de películas vuelve a funcionar'),
      findsOneWidget,
    );
    expect(find.text('El catálogo de iTunes ya no las sirve.'), findsOneWidget);
    expect(find.text('toda la app respeta el safe area'), findsOneWidget);
    expect(find.text('canales HTTP reforzados'), findsOneWidget);
    expect(find.text('¡Entendido!'), findsOneWidget);
    expect(find.text('Ver notas técnicas completas'), findsOneWidget);
  });

  testWidgets('the modal closes without touching the app', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        theme: BrainTheme.darkTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const ChangelogDialog(entries: _entries),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);

    await tester.tap(find.text('¡Entendido!'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });
}
