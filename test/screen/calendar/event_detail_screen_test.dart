// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/event.dart';
import 'package:second_brain/models/recurrence_rule.dart';
import 'package:second_brain/providers/event_type_configs_provider.dart';
import 'package:second_brain/providers/events_provider.dart';
import 'package:second_brain/screen/calendar/event_detail_screen.dart';
import 'package:second_brain/utils/format_prefs.dart';

import '../../helpers/mock_storage_service.dart';

class _EventScreenHost {
  final EventsProvider events;
  final EventTypeConfigsProvider configs;

  const _EventScreenHost(this.events, this.configs);
}

Future<_EventScreenHost> _openScreen(
  WidgetTester tester, {
  String? eventId,
  DateTime? prefillDate,
  TimeOfDay? prefillTime,
  TimeOfDay? prefillEndTime,
  String? prefillTitle,
  double textScale = 1.0,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final storage = MockStorageService();
  final events = EventsProvider(storage: storage);
  final configs = EventTypeConfigsProvider(storage: storage);
  await events.loadEvents();
  await configs.loadConfigs();
  addTearDown(() async {
    await events.flush();
    events.dispose();
    await configs.flush();
    configs.dispose();
  });

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<EventsProvider>.value(value: events),
        ChangeNotifierProvider<EventTypeConfigsProvider>.value(value: configs),
      ],
      child: MaterialApp(
        theme: BrainTheme.darkTheme,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                key: const ValueKey('open-event-screen'),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => EventDetailScreen(
                      eventId: eventId,
                      prefillDate: prefillDate,
                      prefillTime: prefillTime,
                      prefillEndTime: prefillEndTime,
                      prefillTitle: prefillTitle,
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('open-event-screen')));
  await tester.pumpAndSettle();
  return _EventScreenHost(events, configs);
}

void main() {
  setUp(() {
    FormatPrefs.timeFormat24h = true;
    FormatPrefs.dateFormat = 'dayFirst';
  });

  testWidgets('creating an event stores its title, range and recurrence', (
    tester,
  ) async {
    final host = await _openScreen(
      tester,
      prefillDate: DateTime(2030, 5, 8),
      prefillTime: const TimeOfDay(hour: 9, minute: 0),
      prefillEndTime: const TimeOfDay(hour: 10, minute: 30),
    );

    expect(find.text('Nuevo evento'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Revisión anual');
    await tester.ensureVisible(find.text('Cada semana'));
    await tester.tap(find.text('Cada semana'));
    await tester.pump();

    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(host.events.events, hasLength(1));
    final event = host.events.events.single;
    expect(event.title, 'Revisión anual');
    expect(event.startDate, DateTime(2030, 5, 8, 9));
    expect(event.endDate, DateTime(2030, 5, 8, 10, 30));
    expect(event.recurrence?.frequency, RecurrenceFrequency.weekly);
    expect(find.byKey(const ValueKey('open-event-screen')), findsOneWidget);
  });

  testWidgets('empty title is rejected and stays in the form', (tester) async {
    final host = await _openScreen(
      tester,
      prefillDate: DateTime(2030, 5, 8),
      prefillTime: const TimeOfDay(hour: 9, minute: 0),
      prefillEndTime: const TimeOfDay(hour: 10, minute: 0),
    );

    await tester.tap(find.text('Guardar'));
    await tester.pump();

    expect(find.text('El título es obligatorio'), findsOneWidget);
    expect(host.events.events, isEmpty);
    expect(find.text('Nuevo evento'), findsOneWidget);
  });

  testWidgets('editing an event clears its coordinates with the location', (
    tester,
  ) async {
    final storage = MockStorageService();
    final events = EventsProvider(storage: storage);
    final configs = EventTypeConfigsProvider(storage: storage);
    await events.loadEvents();
    await configs.loadConfigs();
    final created = await events.addEvent(
      title: 'Cita con mapa',
      startDate: DateTime(2030, 5, 8, 10),
      location: 'Calle Mayor 1',
      latitude: 40.4168,
      longitude: -3.7038,
    );
    final id = created.unwrap().id;
    await events.flush();
    addTearDown(() async {
      await events.flush();
      events.dispose();
      await configs.flush();
      configs.dispose();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<EventsProvider>.value(value: events),
          ChangeNotifierProvider<EventTypeConfigsProvider>.value(
            value: configs,
          ),
        ],
        child: MaterialApp(
          theme: BrainTheme.darkTheme,
          locale: const Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: EventDetailScreen(eventId: id),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cita con mapa'), findsWidgets);

    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();

    final saveButton = find.widgetWithText(TextButton, 'Guardar');
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    final saved = events.getEventById(id);
    expect(saved, isNotNull);
    expect(saved!.location, isEmpty);
    expect(saved.latitude, isNull);
    expect(saved.longitude, isNull);
  });

  testWidgets('changing all-day on a new event asks before discarding', (
    tester,
  ) async {
    await _openScreen(
      tester,
      prefillDate: DateTime(2030, 5, 8),
      prefillTime: const TimeOfDay(hour: 9, minute: 0),
      prefillEndTime: const TimeOfDay(hour: 10, minute: 0),
    );

    await tester.ensureVisible(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Descartar cambios'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text('Nuevo evento'), findsOneWidget);
  });

  testWidgets('weekly and yearly recurrence rows fit at 320 dp and 1.5x text', (
    tester,
  ) async {
    await _openScreen(
      tester,
      prefillDate: DateTime(2030, 5, 8),
      prefillTime: const TimeOfDay(hour: 9, minute: 0),
      prefillEndTime: const TimeOfDay(hour: 10, minute: 0),
      textScale: 1.5,
      size: const Size(320, 800),
    );

    for (final label in ['Cada semana', 'Cada mes', 'Cada año']) {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'overflowed on $label');
    }
  });

  testWidgets('detail and edit show the configured type icon with no emojis', (
    tester,
  ) async {
    final storage = MockStorageService();
    final events = EventsProvider(storage: storage);
    final configs = EventTypeConfigsProvider(storage: storage);
    await events.loadEvents();
    await configs.loadConfigs();
    final birthdayIcon = configs
        .getConfigForEventType(EventType.birthday)
        .resolvedIcon;
    final created = await events.addEvent(
      title: 'Cumpleaños de Ana',
      startDate: DateTime(2030, 5, 8, 10),
      endDate: DateTime(2030, 5, 8, 11),
      eventType: EventType.birthday,
      description: 'Nota personal',
    );
    final id = created.unwrap().id;
    await events.flush();
    addTearDown(() async {
      await events.flush();
      events.dispose();
      await configs.flush();
      configs.dispose();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<EventsProvider>.value(value: events),
          ChangeNotifierProvider<EventTypeConfigsProvider>.value(
            value: configs,
          ),
        ],
        child: MaterialApp(
          theme: BrainTheme.darkTheme,
          locale: const Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: EventDetailScreen(eventId: id),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(birthdayIcon), findsWidgets);
    expect(find.text('Cumpleaños'), findsOneWidget);
    expect(find.text('Notas / Descripción'), findsOneWidget);

    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();
    expect(find.text('Editar evento'), findsOneWidget);
    expect(find.text('Tipo de evento'), findsOneWidget);
    expect(find.text('Fecha y hora'), findsOneWidget);
    expect(find.text('Gestionar tipos'), findsOneWidget);
    expect(find.byIcon(birthdayIcon), findsWidgets);
    expect(find.byType(Switch), findsOneWidget);

    // Zero emojis anywhere on either screen.
    bool hasEmoji(String text) => text.runes.any(
      (r) => (r >= 0x1F300 && r <= 0x1FAFF) || (r >= 0x2600 && r <= 0x27BF),
    );
    for (final text in find.byType(Text).evaluate()) {
      expect(
        hasEmoji((text.widget as Text).data ?? ''),
        isFalse,
        reason: 'emoji found in detail/edit screen',
      );
    }

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('detail shows start-end range for timed and label for all-day', (
    tester,
  ) async {
    final storage = MockStorageService();
    final events = EventsProvider(storage: storage);
    final configs = EventTypeConfigsProvider(storage: storage);
    await events.loadEvents();
    await configs.loadConfigs();
    final timed = await events.addEvent(
      title: 'Reunión',
      startDate: DateTime(2030, 5, 8, 9),
      endDate: DateTime(2030, 5, 8, 10, 30),
    );
    final allDay = await events.addEvent(
      title: 'Festivo',
      startDate: DateTime(2030, 5, 9),
      endDate: DateTime(2030, 5, 9),
      allDay: true,
    );
    final timedId = timed.unwrap().id;
    final allDayId = allDay.unwrap().id;
    await events.flush();
    addTearDown(() async {
      await events.flush();
      events.dispose();
      await configs.flush();
      configs.dispose();
    });

    for (final entry in [
      (id: timedId, subtitle: '09:00 – 10:30 (1 h)'),
      (id: allDayId, subtitle: 'Todo el día'),
    ]) {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<EventsProvider>.value(value: events),
            ChangeNotifierProvider<EventTypeConfigsProvider>.value(
              value: configs,
            ),
          ],
          child: MaterialApp(
            theme: BrainTheme.darkTheme,
            locale: const Locale('es'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: EventDetailScreen(eventId: entry.id),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(entry.subtitle), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
