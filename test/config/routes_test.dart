// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/routes.dart';
import 'package:second_brain/screen/data/data_screen.dart';
import 'package:second_brain/screen/settings/accessibility_settings_screen.dart';
import 'package:second_brain/screen/settings/data_sources_screen.dart';
import 'package:second_brain/screen/settings/regional_settings_screen.dart';
import 'package:second_brain/widgets/app_chrome.dart';

Widget _unwrapChrome(Widget page) => page is AppChromeShell ? page.child : page;

void main() {
  testWidgets('data route can start the encrypted-backup restore flow', (
    tester,
  ) async {
    BuildContext? routeContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            routeContext = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    final route =
        AppRoutes.onGenerateRoute(
              const RouteSettings(name: AppRoutes.data, arguments: true),
            )
            as PageRouteBuilder<dynamic>;
    final page = route.pageBuilder(
      routeContext!,
      const AlwaysStoppedAnimation<double>(1),
      const AlwaysStoppedAnimation<double>(1),
    );

    expect(page, isA<AppChromeShell>());
    final screen = _unwrapChrome(page);
    expect(screen, isA<DataScreen>());
    expect((screen as DataScreen).startRestoreOnOpen, isTrue);
  });

  testWidgets('regional and accessibility settings have routes', (
    tester,
  ) async {
    BuildContext? routeContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            routeContext = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    Widget routePage(String name) {
      final route =
          AppRoutes.onGenerateRoute(RouteSettings(name: name))
              as PageRouteBuilder<dynamic>;
      return route.pageBuilder(
        routeContext!,
        const AlwaysStoppedAnimation<double>(1),
        const AlwaysStoppedAnimation<double>(1),
      );
    }

    expect(
      _unwrapChrome(routePage(AppRoutes.regionalSettings)),
      isA<RegionalSettingsScreen>(),
    );
    expect(
      _unwrapChrome(routePage(AppRoutes.accessibilitySettings)),
      isA<AccessibilitySettingsScreen>(),
    );
    expect(
      _unwrapChrome(routePage(AppRoutes.dataSources)),
      isA<DataSourcesScreen>(),
    );
  });

  testWidgets('special routes keep their own header instead of the old tab', (
    tester,
  ) async {
    BuildContext? routeContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            routeContext = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    for (final name in [
      AppRoutes.settings,
      AppRoutes.trash,
      AppRoutes.search,
      AppRoutes.inbox,
      AppRoutes.stats,
      AppRoutes.statsTasks,
      AppRoutes.finance,
    ]) {
      final shell = AppRoutes.routes[name]!(routeContext!);
      expect(shell, isA<AppChromeShell>(), reason: name);
      expect(
        (shell as AppChromeShell).showHeader,
        isFalse,
        reason: '$name must not stack the previous module header',
      );
    }

    final calendar = AppRoutes.routes[AppRoutes.calendar]!(routeContext!)
        as AppChromeShell;
    expect(calendar.showHeader, isTrue);
  });

  testWidgets('pushed settings routes default to a single screen header', (
    tester,
  ) async {
    BuildContext? routeContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            routeContext = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    Widget routePage(String name) {
      final route =
          AppRoutes.onGenerateRoute(RouteSettings(name: name))
              as PageRouteBuilder<dynamic>;
      return route.pageBuilder(
        routeContext!,
        const AlwaysStoppedAnimation<double>(1),
        const AlwaysStoppedAnimation<double>(1),
      );
    }

    for (final name in [
      AppRoutes.notifications,
      AppRoutes.permissions,
      AppRoutes.appearance,
      AppRoutes.dataSources,
      AppRoutes.data,
      AppRoutes.widgets,
      AppRoutes.weeklyReview,
      AppRoutes.noteEditor,
    ]) {
      final shell = routePage(name);
      expect(shell, isA<AppChromeShell>(), reason: name);
      expect(
        (shell as AppChromeShell).showHeader,
        isFalse,
        reason: '$name must not stack the previous module header',
      );
    }
  });
}
