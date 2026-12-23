// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/navigation_tabs.dart';
import 'package:second_brain/providers/settings_provider.dart';

void main() {
  group('AppNavTabs', () {
    test('tab ids are unique', () {
      expect(AppNavTabs.ids.toSet().length, AppNavTabs.ids.length);
    });

    test('settings expose exactly the registered tabs', () {
      expect(AppearanceSettings.allAvailableTabs, AppNavTabs.ids);
      for (final id in AppearanceSettings.defaultNavbarTabOrder) {
        expect(
          AppNavTabs.maybeById(id),
          isNotNull,
          reason: 'default navbar tab "$id" is not registered',
        );
      }
    });

    test('indexOf returns the navigation position', () {
      expect(AppNavTabs.indexOf('dashboard'), 0);
      expect(AppNavTabs.indexOf('tasks'), 2);
      expect(AppNavTabs.indexOf('parking'), isNot(-1));
      expect(AppNavTabs.indexOf('medications'), isNot(-1));
      expect(AppNavTabs.indexOf('gym'), AppNavTabs.all.length - 1);
      expect(AppNavTabs.indexOf('unknown'), -1);
    });

    test('byId resolves known ids and falls back to the first tab', () {
      expect(AppNavTabs.byId('trips').id, 'trips');
      expect(AppNavTabs.byId('unknown').id, AppNavTabs.all.first.id);
      expect(AppNavTabs.maybeById('unknown'), isNull);
    });
  });
}
