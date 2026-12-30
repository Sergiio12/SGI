// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/event.dart';
import 'package:second_brain/providers/events_provider.dart';
import 'package:second_brain/screen/calendar/calendar_quick_create_sheet.dart';
import 'package:second_brain/utils/format_prefs.dart';

import '../../helpers/mock_storage_service.dart';

Future<EventsProvider> _pumpHost(
  WidgetTester tester, {
  required DateTime start,
  required DateTime end,
  bool allDay = false,
  void Function(Object? arguments)? onEventRoute,
}) async {
  final storage = MockStorageService();
  final provider = EventsProvider(storage: storage);
  await provider.loadEvents();
  addTearDown(() async {
    await provider.flush();
    provider.dispose();
  });
  await tester.pumpWidget(
    ChangeNotifierProvider<EventsProvider>.value(
      value: provider,
      child: MaterialApp(
        theme: BrainTheme.darkTheme,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routes: {
          '/event': (context) {
            onEventRoute?.call(ModalRoute.of(context)?.settings.arguments);
            return const Scaffold(body: Center(child: Text('full form')));
          },
        },
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                key: const ValueKey('open-quick-create'),
                onPressed: () => showCalendarQuickCreateSheet(
                  context,
                  start: start,
                  end: end,
                  allDay: allDay,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('open-quick-create')));
  await tester.pumpAndSettle();
  return provider;
}

void main() {
  setUp(() {
    FormatPrefs.timeFormat24h = true;
  });

  testWidgets('quick create saves title, range and event type in place', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final provider = await _pumpHost(
      tester,
      start: DateTime(2030, 5, 8, 9),
      end: DateTime(2030, 5, 8, 10, 30),
    );

    expect(find.byKey(const ValueKey('calendar-quick-create-title')), findsOneWidget);
    expect(find.text('09:00'), findsOneWidget);
    expect(find.text('10:30'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('calendar-quick-create-title')),
      'Reunión de equipo',
    );
    await tester.tap(find.text('Reunión'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('calendar-quick-create-save')));
    await tester.pumpAndSettle();

    expect(provider.events, hasLength(1));
    final event = provider.events.single;
    expect(event.title, 'Reunión de equipo');
    expect(event.startDate, DateTime(2030, 5, 8, 9));
    expect(event.endDate, DateTime(2030, 5, 8, 10, 30));
    expect(event.eventType, EventType.meeting);
    expect(find.byKey(const ValueKey('calendar-quick-create-title')), findsNothing);
  });

  testWidgets('empty title stays in sheet; more options hands off the draft', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Object? pushedArgs;
    final provider = await _pumpHost(
      tester,
      start: DateTime(2030, 5, 8, 9),
      end: DateTime(2030, 5, 8, 10),
      onEventRoute: (args) => pushedArgs = args,
    );

    await tester.tap(find.byKey(const ValueKey('calendar-quick-create-save')));
    await tester.pumpAndSettle();
    expect(find.text('El título es obligatorio'), findsOneWidget);
    expect(provider.events, isEmpty);

    await tester.enterText(
      find.byKey(const ValueKey('calendar-quick-create-title')),
      'Cita médica',
    );
    await tester.tap(find.text('Más opciones'));
    await tester.pumpAndSettle();

    expect(find.text('full form'), findsOneWidget);
    expect(pushedArgs, isA<Map>());
    final args = pushedArgs as Map;
    expect(args['prefillTitle'], 'Cita médica');
    expect(args['prefillDate'], DateTime(2030, 5, 8));
    expect(args['prefillTime'], const TimeOfDay(hour: 9, minute: 0));
    expect(args['prefillEndTime'], const TimeOfDay(hour: 10, minute: 0));
  });

  testWidgets('all-day quick create stores 00:01 - 23:59 event', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final provider = await _pumpHost(
      tester,
      start: DateTime(2030, 5, 8),
      end: DateTime(2030, 5, 8),
      allDay: true,
    );

    expect(find.text('Todo el día'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('calendar-quick-create-title')),
      'Puente',
    );
    await tester.tap(find.byKey(const ValueKey('calendar-quick-create-save')));
    await tester.pumpAndSettle();

    expect(provider.events, hasLength(1));
    final event = provider.events.single;
    expect(event.allDay, isTrue);
    expect(event.title, 'Puente');
    expect(event.startDate, DateTime(2030, 5, 8, 0, 1));
    expect(event.endDate, DateTime(2030, 5, 8, 23, 59));
  });

  testWidgets('all-day toggle sets 00:01 - 23:59 and back to timed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final provider = await _pumpHost(
      tester,
      start: DateTime(2030, 5, 8, 9),
      end: DateTime(2030, 5, 8, 10, 30),
    );
    final toggle = find.byKey(const ValueKey('calendar-quick-create-all-day'));
    expect(tester.widget<Switch>(toggle).value, isFalse);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(toggle).value, isTrue);
    expect(find.text('09:00'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('calendar-quick-create-title')),
      'Día completo',
    );
    await tester.tap(find.byKey(const ValueKey('calendar-quick-create-save')));
    await tester.pumpAndSettle();
    final event = provider.events.single;
    expect(event.allDay, isTrue);
    expect(event.startDate, DateTime(2030, 5, 8, 0, 1));
    expect(event.endDate, DateTime(2030, 5, 8, 23, 59));

    // A fresh timed quick-create sheet stays timed.
    final timedProvider = await _pumpHost(
      tester,
      start: DateTime(2030, 5, 8, 9),
      end: DateTime(2030, 5, 8, 10, 30),
    );
    await tester.enterText(
      find.byKey(const ValueKey('calendar-quick-create-title')),
      'Timed',
    );
    await tester.tap(find.byKey(const ValueKey('calendar-quick-create-save')));
    await tester.pumpAndSettle();
    expect(timedProvider.events.single.allDay, isFalse);
    expect(timedProvider.events.single.startDate, DateTime(2030, 5, 8, 9));
  });
}
