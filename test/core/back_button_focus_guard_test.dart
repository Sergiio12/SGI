// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/core/back_button_focus_guard.dart';

void main() {
  testWidgets('first system back unfocuses a text field and keeps the route', (tester) async {
    final guard = const BackButtonFocusGuard();
    WidgetsBinding.instance.addObserver(guard);
    addTearDown(() => WidgetsBinding.instance.removeObserver(guard));
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final navigatorKey = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        home: const Scaffold(body: Text('home')),
      ),
    );
    navigatorKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(body: TextField(focusNode: focus)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(focus.hasFocus, isTrue);

    final consumed = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(consumed, isTrue);
    expect(focus.hasFocus, isFalse);
    expect(find.byType(TextField), findsOneWidget);

    final popped = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(popped, isTrue);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('repeated back presses never pop the field route', (tester) async {
    final guard = const BackButtonFocusGuard();
    WidgetsBinding.instance.addObserver(guard);
    addTearDown(() => WidgetsBinding.instance.removeObserver(guard));
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final navigatorKey = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        home: const Scaffold(body: Text('home')),
      ),
    );
    navigatorKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(body: TextField(focusNode: focus)),
      ),
    );
    await tester.pumpAndSettle();

    for (var i = 0; i < 50; i++) {
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(focus.hasFocus, isTrue, reason: 'iteration $i should focus');
      final consumed = await tester.binding.handlePopRoute();
      await tester.pump();
      expect(consumed, isTrue, reason: 'iteration $i should consume back');
      expect(focus.hasFocus, isFalse, reason: 'iteration $i should unfocus');
      expect(find.byType(TextField), findsOneWidget);
    }
  });

  testWidgets('back keeps normal navigation when no field is focused', (tester) async {
    final guard = const BackButtonFocusGuard();
    WidgetsBinding.instance.addObserver(guard);
    addTearDown(() => WidgetsBinding.instance.removeObserver(guard));
    final navigatorKey = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        home: const Scaffold(body: Text('home')),
      ),
    );
    navigatorKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('detail')),
      ),
    );
    await tester.pumpAndSettle();

    final popped = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(popped, isTrue);
    expect(find.text('detail'), findsNothing);
    expect(find.text('home'), findsOneWidget);
  });
}
