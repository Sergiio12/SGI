// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/providers/trash_provider.dart';
import 'package:second_brain/screen/trash/trash_screen.dart';
import 'package:second_brain/utils/notification_service_v2.dart';

import '../../helpers/mock_storage_service.dart';

class _TrashHost {
  final MockStorageService storage;
  final TasksProvider tasks;
  final TrashProvider trash;
  final NotificationController notifications;

  const _TrashHost(
    this.storage,
    this.tasks,
    this.trash,
    this.notifications,
  );
}

Future<_TrashHost> _pumpTrash(
  WidgetTester tester, {
  List<Task> trashTasks = const [],
  double textScale = 1.0,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final storage = MockStorageService();
  if (trashTasks.isNotEmpty) await storage.saveTrashTasks(trashTasks);
  final tasks = TasksProvider(storage: storage);
  final trash = TrashProvider(storage: storage);
  await tasks.loadTasks();
  await trash.loadTrash();
  final notifications = NotificationController();
  setGlobalNotificationController(notifications);
  addTearDown(() async {
    await tasks.flush();
    tasks.dispose();
    trash.dispose();
    notifications.dispose();
  });

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<TasksProvider>.value(value: tasks),
        ChangeNotifierProvider<TrashProvider>.value(value: trash),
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
        home: const TrashScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _TrashHost(storage, tasks, trash, notifications);
}

Task _deletedTask() {
  final now = DateTime.now();
  return Task(
    id: 'trash-task-1',
    title: 'Tarea olvidada',
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  testWidgets('undo after restoring puts the item back in the trash', (
    tester,
  ) async {
    final host = await _pumpTrash(tester, trashTasks: [_deletedTask()]);
    expect(find.text('Tarea olvidada'), findsOneWidget);

    await tester.tap(find.byTooltip('Restaurar'));
    await tester.pumpAndSettle();

    expect(host.tasks.tasks.map((task) => task.id), ['trash-task-1']);
    expect(host.trash.items, isEmpty);
    expect(host.notifications.activeNotifications, hasLength(1));
    final undo = host.notifications.activeNotifications.single;
    expect(undo.notification.actionLabel, 'Deshacer');

    undo.notification.onAction!();
    await tester.pumpAndSettle();

    expect(host.tasks.tasks, isEmpty);
    expect(host.trash.items.map((item) => item.id), ['trash-task-1']);
    expect(
      (await host.storage.loadTrashTasks()).map((task) => task.id),
      ['trash-task-1'],
    );
    host.notifications.dismissAll();
  });

  testWidgets('closing the search bar clears its filter', (tester) async {
    await _pumpTrash(tester, trashTasks: [_deletedTask()]);

    await tester.tap(find.byTooltip('Buscar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'no coincide');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Tarea olvidada'), findsNothing);

    await tester.tap(find.byTooltip('Buscar'));
    await tester.pumpAndSettle();
    expect(find.text('Tarea olvidada'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('stats and filter bars fit at 320 dp and 1.5x text', (
    tester,
  ) async {
    await _pumpTrash(
      tester,
      trashTasks: [_deletedTask()],
      textScale: 1.5,
      size: const Size(320, 800),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Tarea olvidada'), findsOneWidget);
  });
}
