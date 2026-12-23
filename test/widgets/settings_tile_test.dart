// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/widgets/settings/settings.dart';

Widget wrapApp(Widget child) {
  return MaterialApp(
    theme: ThemeData.dark(),
    home: Scaffold(body: child),
  );
}

void main() {
  group('SettingsSectionHeader', () {
    testWidgets('renders the uppercased title without an icon', (tester) async {
      await tester.pumpWidget(
        wrapApp(const SettingsSectionHeader(title: 'Test Section')),
      );
      expect(find.text('TEST SECTION'), findsOneWidget);
      expect(find.byType(Icon), findsNothing);
    });
  });

  group('SettingsTile', () {
    testWidgets('renders title and subtitle', (tester) async {
      await tester.pumpWidget(wrapApp(
        const SettingsTile(
          icon: Icons.settings,
          title: 'Test Title',
          subtitle: 'Test subtitle description',
        ),
      ));
      expect(find.text('Test Title'), findsOneWidget);
      expect(find.text('Test subtitle description'), findsOneWidget);
      expect(find.byIcon(Icons.settings), findsOneWidget);
    });

    testWidgets('shows trailing widget', (tester) async {
      await tester.pumpWidget(wrapApp(
        const SettingsTile(
          icon: Icons.settings,
          title: 'Title',
          subtitle: 'Sub',
          trailing: Icon(Icons.chevron_right),
        ),
      ));
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    });

    testWidgets('calls onTap when tapped', (tester) async {
      bool tapped = false;
      await tester.pumpWidget(wrapApp(
        SettingsTile(
          icon: Icons.settings,
          title: 'Tap Me',
          subtitle: 'Tap subtitle',
          onTap: () => tapped = true,
        ),
      ));
      await tester.tap(find.text('Tap Me'));
      expect(tapped, true);
    });

    testWidgets('does not crash when onTap is null', (tester) async {
      await tester.pumpWidget(wrapApp(
        const SettingsTile(
          icon: Icons.settings,
          title: 'No Tap',
          subtitle: 'Sub',
        ),
      ));
      expect(find.text('No Tap'), findsOneWidget);
    });
  });

  group('SettingsSwitchTile', () {
    testWidgets('renders with switch and toggles it', (tester) async {
      bool value = false;
      await tester.pumpWidget(wrapApp(
        SettingsSwitchTile(
          icon: Icons.notifications,
          title: 'Notifications',
          subtitle: 'Enable notifications',
          value: value,
          onChanged: (v) => value = v,
        ),
      ));

      expect(find.text('Notifications'), findsOneWidget);
      expect(find.byType(Switch), findsOneWidget);

      await tester.tap(find.byType(Switch));
      expect(value, true);
    });
  });

  group('SettingsNavigationTile', () {
    testWidgets('renders with chevron', (tester) async {
      await tester.pumpWidget(wrapApp(
        SettingsNavigationTile(
          icon: Icons.lock,
          title: 'Privacy',
          subtitle: 'Security settings',
          onTap: () {},
        ),
      ));
      expect(find.text('Privacy'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
    });
  });

  group('SettingsGroup', () {
    testWidgets('shows grouped tiles with dividers and keeps taps working', (
      tester,
    ) async {
      bool tapped = false;
      await tester.pumpWidget(
        wrapApp(
          SettingsGroup(
            children: [
              SettingsTile(
                icon: Icons.settings,
                title: 'First',
                onTap: () => tapped = true,
              ),
              const SettingsTile(icon: Icons.lock, title: 'Second'),
            ],
          ),
        ),
      );

      expect(find.text('First'), findsOneWidget);
      expect(find.text('Second'), findsOneWidget);
      expect(find.byType(Divider), findsOneWidget);

      await tester.tap(find.text('First'));
      expect(tapped, true);
    });
  });

  group('SettingsRadioGroupTile', () {
    testWidgets('reports the chosen option and keeps a 48px touch target', (
      tester,
    ) async {
      String? selected;
      await tester.pumpWidget(
        wrapApp(
          SettingsRadioGroupTile(
            icon: Icons.view_list_rounded,
            title: 'Mode',
            options: const <(String, String, IconData?)>[
              ('a', 'Alpha', null),
              ('b', 'Beta', Icons.label_outline),
            ],
            selectedValue: 'a',
            onChanged: (value) => selected = value,
          ),
        ),
      );

      await tester.tap(find.text('Beta'));
      expect(selected, 'b');
      expect(find.byType(InkWell), findsNWidgets(2));
      for (final element in find.byType(InkWell).evaluate()) {
        final box = element.renderObject! as RenderBox;
        expect(box.size.height, greaterThanOrEqualTo(48));
      }
    });
  });
}
