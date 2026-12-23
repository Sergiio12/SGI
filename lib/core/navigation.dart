// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/widgets.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// Navigator of the first-run onboarding MaterialApp.
///
/// It must be a different key from [appNavigatorKey]: the onboarding tree is
/// replaced by the main app with a second runApp, and reusing the same global
/// key during that handover leaves the old screen mounted with a spinner.
final GlobalKey<NavigatorState> onboardingNavigatorKey =
    GlobalKey<NavigatorState>();

/// Navigator of the startup recovery MaterialApp.
final GlobalKey<NavigatorState> startupNavigatorKey =
    GlobalKey<NavigatorState>();

/// The navigator of whichever root is currently mounted. Dialogs can be shown
/// during onboarding or recovery, before the main app exists.
BuildContext? activeNavigatorContext() =>
    appNavigatorKey.currentContext ??
    onboardingNavigatorKey.currentContext ??
    startupNavigatorKey.currentContext;

/// Lets a screen react when a pushed route is popped back to it.
final RouteObserver<ModalRoute<dynamic>> appRouteObserver =
    RouteObserver<ModalRoute<dynamic>>();
