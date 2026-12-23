// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/utils/global_settings.dart';
import 'package:second_brain/widgets/skeleton_card.dart';
import '../helpers/in_memory_settings_storage.dart';
import '../helpers/memory_secure_value_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpCard(WidgetTester tester, double height) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(child: SkeletonCard(height: height)),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('a card sized for a list row lays out without overflowing',
      (tester) async {
    await pumpCard(tester, 120);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the shortest skeleton rows compress instead of overflowing',
      (tester) async {
    for (final height in const [90.0, 76.0, 64.0]) {
      await pumpCard(tester, height);
      expect(
        tester.takeException(),
        isNull,
        reason: 'SkeletonCard(height: $height) reported a layout exception',
      );
    }
  });

  testWidgets('placeholders shimmer by default and go static when disabled',
      (tester) async {
    await pumpCard(tester, 120);
    expect(find.byType(ShaderMask), findsOneWidget);

    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.setShimmerEnabled(false);
    setGlobalSettings(settings);

    await pumpCard(tester, 120);
    expect(find.byType(ShaderMask), findsNothing);

    settings.dispose();
    clearGlobalSettings();
  });
}
