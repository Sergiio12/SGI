// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/services/app_update_service.dart';
import 'package:second_brain/widgets/app_update_dialog.dart';

final _announcement = AppUpdateAnnouncement(
  sha: 'abc123',
  title: 'nuevo motor de búsqueda',
  details: 'Ahora encuentra notas dentro del contenido.',
  url: Uri.parse('https://github.com/Sergiio12/SGI/commit/abc123'),
);

Widget _app(Widget home) => MaterialApp(
  locale: const Locale('es'),
  theme: BrainTheme.darkTheme,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

void main() {
  testWidgets('shows the change and the two ways to silence it', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(Scaffold(body: AppUpdateDialog(announcement: _announcement))),
    );
    await tester.pumpAndSettle();

    expect(find.text('Novedades en SGI'), findsOneWidget);
    expect(
      find.text(
        'Hay cambios nuevos en la aplicación. Conviene echarles un vistazo.',
      ),
      findsOneWidget,
    );
    expect(find.text('nuevo motor de búsqueda'), findsOneWidget);
    expect(
      find.text('Ahora encuentra notas dentro del contenido.'),
      findsOneWidget,
    );
    expect(find.text('No mostrar más'), findsOneWidget);
    expect(find.text('Ver en GitHub'), findsOneWidget);
    expect(
      find.text('Puedes desactivar estos avisos en Ajustes > Notificaciones.'),
      findsOneWidget,
    );
  });

  testWidgets('No mostrar más closes the modal with the disable result', (
    tester,
  ) async {
    bool? result;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await showDialog<bool>(
                  context: context,
                  builder: (_) => AppUpdateDialog(announcement: _announcement),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.tap(find.text('No mostrar más'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(result, isTrue);
  });
}
