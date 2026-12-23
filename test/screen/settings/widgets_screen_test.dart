// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/events_provider.dart';
import 'package:second_brain/providers/finance_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/screen/settings/widgets_screen.dart';
import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

void main() {
  testWidgets('widgets screen previews the widget and offers no dead control', (
    tester,
  ) async {
    final storage = MockStorageService();
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final finance = FinanceProvider(storage: storage);
    final events = EventsProvider(storage: storage);
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<FinanceProvider>.value(value: finance),
          ChangeNotifierProvider<EventsProvider>.value(value: events),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: WidgetsScreen(),
        ),
      ),
    );

    expect(find.text("Today's tasks widget"), findsOneWidget);
    expect(
      find.textContaining('Home screen widgets are not available yet'),
      findsOneWidget,
    );
    // The screen used to explain how to install widgets that did not exist.
    expect(find.text('HOW TO INSTALL'), findsNothing);
    expect(find.text('Android'), findsNothing);
    expect(find.text('iOS'), findsNothing);
    // The size dropdown used to write `widget_size`, a value no code path ever
    // read (there is no Android widget and SGIWidget.swift is not in any Xcode
    // target). Offering it made the screen promise something it could not do.
    expect(find.text('Widget size'), findsNothing);
    expect(find.byType(DropdownButton<String>), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
    events.dispose();
    finance.dispose();
    tasks.dispose();
  });
}
