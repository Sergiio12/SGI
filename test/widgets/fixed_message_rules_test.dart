// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/core/floating_ui_state.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/services/app_permissions.dart';
import 'package:second_brain/utils/notification_service_v2.dart';
import 'package:second_brain/widgets/fixed_message_rules.dart';
import 'package:second_brain/widgets/fixed_messages.dart';

Widget _app({
  required String screenId,
  required AppPermissionStatus permissions,
}) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: FixedMessageScreenScope(
      screenId: screenId,
      child: AnimatedBuilder(
        animation: FixedMessageRules.revision,
        builder: (context, _) {
          final messages = FixedMessageRules.resolveGlobal(
            FixedMessageRuleContext(
              context: context,
              screenId: FixedMessageScreenScope.of(context),
              permissions: permissions,
              onPermissionDismiss: () {},
            ),
          );
          return Scaffold(body: FixedMessageStack(messages: messages));
        },
      ),
    ),
  );
}

void main() {
  setUp(() {
    FloatingUiState.resetForTest();
    FixedMessageRules.resetSessionForTest();
  });
  tearDown(() {
    FloatingUiState.resetForTest();
    FixedMessageRules.resetSessionForTest();
  });

  testWidgets('permission warnings appear on every screen', (tester) async {
    const locationMissing = AppPermissionStatus(
      notifications: true,
      exactAlarms: true,
      location: false,
    );
    for (final screen in [
      FixedMessageScreens.notes,
      FixedMessageScreens.finance,
      FixedMessageScreens.medications,
      FixedMessageScreens.trips,
      FixedMessageScreens.dashboard,
    ]) {
      await tester.pumpWidget(
        _app(screenId: screen, permissions: locationMissing),
      );
      await tester.pump();
      expect(
        find.text('Permissions needed'),
        findsOneWidget,
        reason: 'missing location must warn on $screen',
      );
      expect(find.textContaining('map'), findsOneWidget);
    }
  });

  testWidgets('missing reminders warn on screens without reminders too', (
    tester,
  ) async {
    const notificationsMissing = AppPermissionStatus(
      notifications: false,
      exactAlarms: true,
      location: true,
    );
    for (final screen in [
      FixedMessageScreens.tasks,
      FixedMessageScreens.notes,
      FixedMessageScreens.medications,
      FixedMessageScreens.gym,
    ]) {
      await tester.pumpWidget(
        _app(screenId: screen, permissions: notificationsMissing),
      );
      await tester.pump();
      expect(
        find.text('Permissions needed'),
        findsOneWidget,
        reason: 'missing notifications must warn on $screen',
      );
      expect(find.textContaining('reminders'), findsOneWidget);
    }
  });

  testWidgets('multiple relevant permissions keep the generic body', (
    tester,
  ) async {
    const bothMissing = AppPermissionStatus(
      notifications: false,
      exactAlarms: true,
      location: false,
    );

    await tester.pumpWidget(
      _app(screenId: FixedMessageScreens.settings, permissions: bothMissing),
    );
    await tester.pump();

    expect(find.text('Permissions needed'), findsOneWidget);
    expect(
      find.text('SGI may not work normally. Enable them so everything works.'),
      findsOneWidget,
    );
  });

  testWidgets('the resolved permission warning is the only global message', (
    tester,
  ) async {
    const missing = AppPermissionStatus(
      notifications: false,
      exactAlarms: true,
      location: true,
    );
    await tester.pumpWidget(
      _app(screenId: FixedMessageScreens.tasks, permissions: missing),
    );
    await tester.pump();

    final message = tester
        .widget<FixedMessageStack>(find.byType(FixedMessageStack))
        .messages
        .single;
    expect(message.id, 'permissions');
    expect(message.type, NotificationType.warning);
  });

  testWidgets('closing a global warning hides it on every screen', (
    tester,
  ) async {
    const missing = AppPermissionStatus(
      notifications: false,
      exactAlarms: true,
      location: true,
    );
    await tester.pumpWidget(
      _app(screenId: FixedMessageScreens.tasks, permissions: missing),
    );
    await tester.pump();
    expect(find.text('Permissions needed'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    expect(find.text('Permissions needed'), findsNothing);

    await tester.pumpWidget(
      _app(screenId: FixedMessageScreens.notes, permissions: missing),
    );
    await tester.pump();
    expect(find.text('Permissions needed'), findsNothing);

    await tester.pumpWidget(
      _app(screenId: FixedMessageScreens.dashboard, permissions: missing),
    );
    await tester.pump();
    expect(find.text('Permissions needed'), findsNothing);
  });

  testWidgets('a changed condition shows the global warning again', (
    tester,
  ) async {
    const notificationsMissing = AppPermissionStatus(
      notifications: false,
      exactAlarms: true,
      location: true,
    );
    const locationMissing = AppPermissionStatus(
      notifications: true,
      exactAlarms: true,
      location: false,
    );

    await tester.pumpWidget(
      _app(
        screenId: FixedMessageScreens.tasks,
        permissions: notificationsMissing,
      ),
    );
    await tester.pump();
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    expect(find.text('Permissions needed'), findsNothing);

    await tester.pumpWidget(
      _app(screenId: FixedMessageScreens.tasks, permissions: locationMissing),
    );
    await tester.pump();
    expect(find.text('Permissions needed'), findsOneWidget);
    expect(find.textContaining('map'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    await tester.pumpWidget(
      _app(
        screenId: FixedMessageScreens.tasks,
        permissions: AppPermissionStatus.ready,
      ),
    );
    await tester.pump();
    expect(find.text('Permissions needed'), findsNothing);

    await tester.pumpWidget(
      _app(
        screenId: FixedMessageScreens.tasks,
        permissions: notificationsMissing,
      ),
    );
    await tester.pump();
    expect(find.text('Permissions needed'), findsOneWidget);
  });
}
