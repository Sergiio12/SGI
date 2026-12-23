// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../services/app_permissions.dart';
import '../../services/notification_service.dart';
import '../../utils/notification_service_v2.dart';
import '../../widgets/fixed_messages.dart';
import '../../widgets/settings/settings.dart';

/// Explains and requests every permission the app can need. Shown once after
/// onboarding and reachable later from the fixed warning banner, Settings and
/// Help, so a denied permission is never a dead end.
class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({
    super.key,
    this.autoRequest = false,
    this.firstRun = false,
  });

  /// Fires the OS dialogs as soon as the explanation is on screen.
  final bool autoRequest;

  /// Hides the back button and offers "Not now" as the way forward.
  final bool firstRun;

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen>
    with WidgetsBindingObserver {
  AppPermissionStatus? _status;
  bool _busy = false;
  bool _autoRequested = false;
  bool _noticeDismissed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Exact alarms are granted in a system screen. Re-read the status when
    // the user comes back and clear a request that never completed.
    if (_busy) setState(() => _busy = false);
    unawaited(_load());
  }

  Future<void> _load() async {
    final status = await AppPermissions.refresh();
    if (!mounted) return;
    setState(() {
      _status = status;
      _noticeDismissed = false;
    });
    if (widget.autoRequest &&
        !_autoRequested &&
        !status.allGranted &&
        (Platform.isAndroid || Platform.isIOS)) {
      _autoRequested = true;
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (mounted) await _requestAll(showError: false);
    }
  }

  Future<void> _requestAll({bool showError = true}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final status = await AppPermissions.requestAll();
      if (!mounted) return;
      setState(() {
        _status = status;
        _noticeDismissed = false;
      });
    } catch (_) {
      if (mounted && showError) _showError();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestOne(AppPermission permission) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final status = await AppPermissions.request(permission);
      if (!mounted) return;
      setState(() {
        _status = status;
        _noticeDismissed = false;
      });
    } catch (_) {
      if (permission == AppPermission.notifications) {
        // The in-app prompt can no longer appear after a permanent denial.
        await NotificationService.openNotificationSettings();
      }
      if (mounted) _showError();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showError() {
    showErrorDialog(AppLocalizations.of(context).permissionsError);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final status = _status;
    final permissions = AppPermissions.all;
    final granted = status == null
        ? 0
        : permissions.where(status.granted).length;
    final pending = status == null
        ? permissions.length
        : permissions.length - granted;
    final showWarning = status != null && !_noticeDismissed && pending > 0;

    return Scaffold(
      backgroundColor: colors.scaffoldBackground,
      appBar: widget.firstRun
          ? null
          : AppBar(title: Text(l10n.permissionsTitle)),
      body: SafeArea(
        top: widget.firstRun,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      widget.firstRun ? 16 : 4,
                      16,
                      20,
                    ),
                    children: [
                      if (showWarning) ...[
                        FixedMessageStack(
                          padding: EdgeInsets.zero,
                          messages: [
                            FixedMessage(
                              type: NotificationType.warning,
                              title: l10n.permissionsWarningTitle,
                              message: l10n.permissionsWarningBody,
                              onClose: () =>
                                  setState(() => _noticeDismissed = true),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                      _PermissionHero(
                        granted: granted,
                        total: permissions.length,
                        allGranted: status?.allGranted ?? false,
                      ),
                      const SizedBox(height: 16),
                      if (status == null)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 48),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else ...[
                        for (final permission in permissions)
                          _PermissionCard(
                            permission: permission,
                            granted: status.granted(permission),
                            busy: _busy,
                            onRequest: () => _requestOne(permission),
                          ),
                        const SizedBox(height: 18),
                        _WhyPermissions(),
                      ],
                    ],
                  ),
                ),
                SettingsBottomBar(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          key: const Key('permissions-primary'),
                          onPressed: _busy || status == null
                              ? null
                              : pending > 0
                              ? () => _requestAll()
                              : () => Navigator.of(context).pop(),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            backgroundColor: colors.accent,
                            foregroundColor: colors.onAccent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                BrainRadius.scale(14),
                              ),
                            ),
                          ),
                          icon: _busy
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: colors.onAccent,
                                  ),
                                )
                              : Icon(
                                  pending > 0
                                      ? Icons.shield_outlined
                                      : Icons.check_rounded,
                                  size: 19,
                                ),
                          label: Text(
                            pending > 0
                                ? l10n.permissionsRequestAll
                                : widget.firstRun
                                ? l10n.permissionsContinue
                                : l10n.close,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      if (widget.firstRun)
                        TextButton(
                          key: const Key('permissions-later'),
                          onPressed: _busy
                              ? null
                              : () => Navigator.of(context).pop(),
                          child: Text(
                            l10n.permissionsLater,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: colors.textTertiary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PermissionHero extends StatelessWidget {
  final int granted;
  final int total;
  final bool allGranted;

  const _PermissionHero({
    required this.granted,
    required this.total,
    required this.allGranted,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final title = allGranted
        ? l10n.permissionsReadyTitle
        : l10n.permissionsHeroTitle;
    final body = allGranted
        ? l10n.permissionsReadyBody
        : l10n.permissionsHeroBody;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
        border: Border.all(color: colors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                allGranted ? Icons.verified_outlined : Icons.shield_outlined,
                color: colors.textSecondary,
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!allGranted) ...[
                      Text(
                        l10n.permissionsEyebrow.toUpperCase(),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: colors.textTertiary,
                        ),
                      ),
                      const SizedBox(height: 3),
                    ],
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                        letterSpacing: -0.2,
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            body,
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    for (var i = 0; i < total; i++) ...[
                      Expanded(
                        child: Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: i < granted ? colors.accent : colors.border,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      if (i < total - 1) const SizedBox(width: 5),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                l10n.permissionsProgress(granted, total),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  final AppPermission permission;
  final bool granted;
  final bool busy;
  final VoidCallback onRequest;

  const _PermissionCard({
    required this.permission,
    required this.granted,
    required this.busy,
    required this.onRequest,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final (title, body, icon) = switch (permission) {
      AppPermission.notifications => (
        l10n.permissionsNotificationsTitle,
        l10n.permissionsNotificationsBody,
        Icons.notifications_active_outlined,
      ),
      AppPermission.exactAlarms => (
        l10n.permissionsExactAlarmsTitle,
        l10n.permissionsExactAlarmsBody,
        Icons.alarm_on_outlined,
      ),
      AppPermission.location => (
        l10n.permissionsLocationTitle,
        l10n.permissionsLocationBody,
        Icons.location_on_outlined,
      ),
    };
    return Container(
      key: Key('permission-card-${permission.name}'),
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.hairline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 21, color: colors.textSecondary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceVariant,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        granted
                            ? l10n.permissionsGranted
                            : l10n.permissionsPending,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (granted)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 2, 4, 0),
              child: Icon(
                Icons.check_rounded,
                size: 20,
                color: colors.accentText,
              ),
            )
          else
            OutlinedButton(
              key: Key('permission-allow-${permission.name}'),
              onPressed: busy ? null : onRequest,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                foregroundColor: colors.accentText,
                side: BorderSide(color: colors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: Text(l10n.permissionsAllow),
            ),
        ],
      ),
    );
  }
}

class _WhyPermissions extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.lock_outline_rounded, size: 16, color: colors.textTertiary),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.permissionsWhyTitle,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                l10n.permissionsWhyBody,
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.4,
                  color: colors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
