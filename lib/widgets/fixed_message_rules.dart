// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../config/routes.dart';
import '../l10n/app_localizations.dart';
import '../services/app_permissions.dart';
import '../utils/notification_service_v2.dart';
import 'fixed_messages.dart';

/// Stable identifiers for the screens that can host fixed messages.
///
/// The tab ids match AppNavTabs. [general] is the fallback for a route that
/// has no explicit scope, so a new screen keeps the safe global defaults until
/// it declares its own requirements.
abstract final class FixedMessageScreens {
  static const String general = 'general';
  static const String dashboard = 'dashboard';
  static const String calendar = 'calendar';
  static const String tasks = 'tasks';
  static const String projects = 'projects';
  static const String goals = 'goals';
  static const String notes = 'notes';
  static const String diary = 'diary';
  static const String finance = 'finance';
  static const String trips = 'trips';
  static const String parking = 'parking';
  static const String media = 'media';
  static const String games = 'games';
  static const String books = 'books';
  static const String medications = 'medications';
  static const String gym = 'gym';
  static const String settings = 'settings';
}

/// Declares which screen is currently rendered.
///
/// HomeScreen wraps every tab with this scope. A screen that needs a
/// different screen id (for example a settings subroute) can override it as
/// long as the messages are resolved inside that subtree.
class FixedMessageScreenScope extends InheritedWidget {
  const FixedMessageScreenScope({
    super.key,
    required this.screenId,
    required super.child,
  });

  final String screenId;

  static String of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<FixedMessageScreenScope>()
            ?.screenId ??
        FixedMessageScreens.general;
  }

  @override
  bool updateShouldNotify(FixedMessageScreenScope oldWidget) {
    return oldWidget.screenId != screenId;
  }
}

/// Everything a global rule may need to decide whether to show a message.
class FixedMessageRuleContext {
  const FixedMessageRuleContext({
    required this.context,
    required this.screenId,
    required this.permissions,
    required this.onPermissionDismiss,
  });

  final BuildContext context;
  final String screenId;
  final AppPermissionStatus? permissions;
  final VoidCallback onPermissionDismiss;
}

typedef FixedMessageRuleBuilder =
    FixedMessage? Function(FixedMessageRuleContext context);

/// One declarative global-message rule.
///
/// Add a rule to [FixedMessageRules] with its scope and, optionally, the
/// screens where it applies. Screen-specific messages do not belong here:
/// they are created by their screen and passed to the stack directly.
class FixedMessageRule {
  const FixedMessageRule({
    required this.id,
    required this.scope,
    required this.build,
    this.screens,
    this.conditionKey,
  });

  final String id;
  final FixedMessageScope scope;

  /// Null means every screen. An empty set would disable the rule.
  final Set<String>? screens;
  final FixedMessageRuleBuilder build;

  /// Identifies the concrete circumstance behind the rule. A dismissed
  /// message only stays hidden while this key is unchanged; null means the
  /// rule cannot evaluate its state yet and must not clear a dismissal.
  final String? Function(FixedMessageRuleContext context)? conditionKey;

  bool appliesTo(String screenId) {
    if (scope != FixedMessageScope.global) return false;
    return screens == null || screens!.contains(screenId);
  }
}

/// The single registry for messages that are not owned by one screen.
///
/// Global rules apply to every screen; screen-specific messages are supplied
/// by the screen itself.
abstract final class FixedMessageRules {
  /// Global rules, evaluated in order. The permission warning is the only
  /// cross-cutting rule today; new ones can be appended without touching the
  /// screens that render the stack.
  static final List<FixedMessageRule> _rules = <FixedMessageRule>[
    FixedMessageRule(
      id: 'permissions',
      scope: FixedMessageScope.global,
      build: _buildPermissionWarning,
      conditionKey: _permissionConditionKey,
    ),
  ];

  static final Map<String, String> _dismissed = <String, String>{};
  static final ValueNotifier<int> _revision = ValueNotifier<int>(0);

  /// Notifies every host when a global message is dismissed or restored.
  static ValueListenable<int> get revision => _revision;

  /// Hides a global message for the rest of the app session.
  static void dismiss(String id, String conditionKey) {
    if (_dismissed[id] == conditionKey) return;
    _dismissed[id] = conditionKey;
    _revision.value++;
  }

  /// Starts a fresh app session so dismissed global messages can return.
  static void beginSession() {
    if (_dismissed.isEmpty) return;
    _dismissed.clear();
    _revision.value++;
  }

  @visibleForTesting
  static void resetSessionForTest() => beginSession();

  static List<FixedMessage> resolveGlobal(FixedMessageRuleContext context) {
    final result = <FixedMessage>[];
    for (final rule in _rules) {
      if (!rule.appliesTo(context.screenId)) continue;
      final conditionKey = rule.conditionKey?.call(context);
      final message = rule.build(context);
      if (message == null) {
        // The circumstance is gone (for example all permissions are granted):
        // a future warning is a new event and must be shown again.
        if (conditionKey != null) _dismissed.remove(rule.id);
        continue;
      }
      final key =
          conditionKey ?? '${message.title}\u0000${message.message}';
      if (_dismissed[rule.id] == key) continue;
      _dismissed.remove(rule.id);
      result.add(
        FixedMessage(
          id: message.id,
          type: message.type,
          title: message.title,
          message: message.message,
          actionLabel: message.actionLabel,
          onAction: message.onAction,
          footer: message.footer,
          onClose: () {
            dismiss(rule.id, key);
            message.onClose?.call();
          },
        ),
      );
    }
    return result;
  }

  static String? _permissionConditionKey(FixedMessageRuleContext context) {
    final status = context.permissions;
    if (status == null) return null;
    return status.pending.map((permission) => permission.name).join(',');
  }

  static FixedMessage? _buildPermissionWarning(
    FixedMessageRuleContext context,
  ) {
    final status = context.permissions;
    if (status == null || status.allGranted) return null;

    // Global messages belong to every screen: a missing permission header
    // must not disappear just because the module does not use that permission
    // directly (the user may enable it before changing screens).
    final pending = status.pending.toList(growable: false);
    if (pending.isEmpty) return null;

    final l10n = AppLocalizations.of(context.context);
    return FixedMessage(
      id: 'permissions',
      type: NotificationType.warning,
      title: l10n.permissionsBannerTitle,
      message: _body(l10n, pending),
      actionLabel: l10n.permissionsBannerAction,
      onAction: () async {
        await Navigator.pushNamed(context.context, AppRoutes.permissions);
        if (!context.context.mounted) return;
        await AppPermissions.refresh();
      },
      onClose: context.onPermissionDismiss,
    );
  }

  static String _body(AppLocalizations l10n, List<AppPermission> pending) {
    if (pending.length != 1) return l10n.permissionsBannerBody;
    return switch (pending.single) {
      AppPermission.notifications => l10n.permissionsNotificationsBody,
      AppPermission.exactAlarms => l10n.permissionsExactAlarmsBody,
      AppPermission.location => l10n.permissionsLocationBody,
    };
  }
}
