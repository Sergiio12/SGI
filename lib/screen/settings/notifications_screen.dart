// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../providers/settings_provider.dart';
import '../../services/app_permissions.dart';
import '../../services/notification_service.dart';
import '../../services/official_channel.dart';
import '../../utils/notification_service_v2.dart';
import '../../utils/format_prefs.dart';
import '../../widgets/fixed_messages.dart';
import '../../widgets/settings/settings.dart';
import '../../utils/app_pickers.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Consumer<SettingsProvider>(
      builder: (context, settings, _) {
        return SettingsPage(
          title: l10n.notifications,
          children: [
            _NotificationsMessages(
              notificationsEnabled: settings.notificationsEnabled,
            ),
            _MasterCard(
              enabled: settings.notificationsEnabled,
              onChanged: (value) =>
                  _setNotificationsEnabled(context, settings, value),
            ),
            SettingsSectionHeader(title: l10n.notificationsTimeZoneSection),
            SettingsGroup(
              children: [
                TimezonePickerTile(
                  timezone: settings.timezone,
                  onChanged: settings.setTimezone,
                  onUseDevice: (value) =>
                      settings.setTimezone(value, followDevice: true),
                ),
                if (Platform.isAndroid) const _ExactAlarmTile(),
              ],
            ),
            SettingsNote(
              text: l10n.notificationsTimezoneSubtitle,
              icon: Icons.info_outline_rounded,
            ),
            SettingsSectionHeader(title: l10n.taskRemindersSection),
            _NotificationSection(
              enabled: settings.notificationsEnabled,
              child: SettingsGroup(
                children: [
                  SettingsSwitchTile(
                    icon: Icons.schedule_rounded,
                    title: l10n.reminder24hBefore,
                    subtitle: l10n.reminder24hSubtitle,
                    value: settings.remind24h,
                    onChanged: settings.setRemind24h,
                  ),
                  SettingsSwitchTile(
                    icon: Icons.timer_outlined,
                    title: l10n.reminderOneHour,
                    subtitle: l10n.reminder1hSubtitle,
                    value: settings.remind1h,
                    onChanged: settings.setRemind1h,
                  ),
                  SettingsSwitchTile(
                    icon: Icons.badge_rounded,
                    title: l10n.badgeOnAppIcon,
                    subtitle: l10n.badgeOnAppIconSubtitle,
                    value: settings.appIconBadge,
                    onChanged: settings.setAppIconBadge,
                  ),
                  _ReminderMinutesPicker(
                    minutes: settings.defaultReminderMinutes,
                    onChanged: settings.setDefaultReminderMinutes,
                  ),
                ],
              ),
            ),
            SettingsSectionHeader(title: l10n.quietHoursSection),
            _NotificationSection(
              enabled: settings.notificationsEnabled,
              child: SettingsGroup(
                children: [
                  SettingsSwitchTile(
                    icon: Icons.nightlight_round,
                    title: l10n.quietHours,
                    subtitle: l10n.quietHoursSubtitle,
                    value: settings.quietHoursEnabled,
                    onChanged: settings.setQuietHoursEnabled,
                  ),
                  if (settings.quietHoursEnabled)
                    _TimeRangePicker(
                      start: settings.quietStart,
                      end: settings.quietEnd,
                      onStartChanged: settings.setQuietStart,
                      onEndChanged: settings.setQuietEnd,
                    ),
                ],
              ),
            ),
            SettingsSectionHeader(title: l10n.preferencesSection),
            _NotificationSection(
              enabled: settings.notificationsEnabled,
              child: Column(
                children: [
                  SettingsGroup(
                    children: [
                      SettingsSwitchTile(
                        icon: Icons.warning_amber_outlined,
                        title: l10n.overdueTasksTitle,
                        subtitle: l10n.overdueTasksSubtitle,
                        value: settings.notifyOnOverdue,
                        onChanged: settings.setNotifyOnOverdue,
                      ),
                      SettingsSwitchTile(
                        icon: Icons.layers_rounded,
                        title: l10n.groupNotifications,
                        subtitle: l10n.groupNotificationsSubtitle,
                        value: settings.groupNotifications,
                        onChanged: settings.setGroupNotifications,
                      ),
                    ],
                  ),
                  _TestNotificationTile(
                    label: l10n.sendTestNotification,
                    onTap: () {
                      NotificationService.showInstantNotification(
                        title: l10n.testNotificationTitle,
                        body: l10n.testNotificationBody,
                      );
                      showSuccessNotification(l10n.testNotificationSent);
                    },
                  ),
                ],
              ),
            ),
            SettingsSectionHeader(title: l10n.dailySummarySection),
            _NotificationSection(
              enabled: settings.notificationsEnabled,
              child: SettingsGroup(
                children: [
                  SettingsSwitchTile(
                    icon: Icons.wb_sunny_rounded,
                    title: l10n.dailySummary,
                    subtitle: l10n.dailySummarySubtitle,
                    value: settings.dailyNotificationEnabled,
                    onChanged: settings.setDailyNotificationEnabled,
                  ),
                  if (settings.dailyNotificationEnabled)
                    _DailySummaryTimeTile(
                      time: settings.dailyNotificationTime,
                      onChanged: settings.setDailyNotificationTime,
                    ),
                ],
              ),
            ),
            SettingsSectionHeader(title: l10n.backupReminderSection),
            _NotificationSection(
              enabled: settings.notificationsEnabled,
              child: SettingsGroup(
                children: [
                  SettingsSwitchTile(
                    icon: Icons.backup_outlined,
                    title: l10n.backupReminderTitle,
                    subtitle: l10n.backupReminderSubtitle,
                    value: settings.portableBackupReminderEnabled,
                    onChanged: settings.setPortableBackupReminderEnabled,
                  ),
                ],
              ),
            ),
            SettingsSectionHeader(title: l10n.appUpdatesSection),
            SettingsGroup(
              children: [
                SettingsSwitchTile(
                  icon: Icons.campaign_rounded,
                  title: l10n.appUpdatesTitle,
                  subtitle: l10n.appUpdatesSubtitle,
                  value: settings.appUpdateAlertsEnabled,
                  onChanged: settings.setAppUpdateAlertsEnabled,
                ),
              ],
            ),
            SettingsSectionHeader(title: l10n.officialChannelSection),
            SettingsGroup(
              children: [
                SettingsTile(
                  icon: Icons.cloud_done_outlined,
                  title: l10n.officialChannelTitle,
                  subtitle: settings.officialChannelBaseUrl.isEmpty
                      ? l10n.officialChannelUsingGitHub
                      : settings.officialChannelBaseUrl,
                  trailing: Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: BrainColors.of(context).textTertiary,
                  ),
                  onTap: () => _editOfficialChannel(context, settings),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Future<void> _setNotificationsEnabled(
    BuildContext context,
    SettingsProvider settings,
    bool enabled,
  ) async {
    final l10n = AppLocalizations.of(context);
    if (!enabled) {
      await settings.setNotificationsEnabled(false);
      unawaited(AppPermissions.refresh());
      return;
    }
    bool granted;
    try {
      granted = await NotificationService.requestNotificationPermission();
    } catch (_) {
      if (!context.mounted) return;
      showErrorDialog(l10n.notificationPermissionDenied);
      return;
    }
    if (!context.mounted) return;
    if (!granted) {
      showErrorDialog(l10n.notificationPermissionDenied);
      return;
    }
    // Without exact-alarm access Android is free to deliver reminders minutes
    // or hours late. Ask for it now, then enabling the setting reschedules
    // everything with the new alarm mode.
    if (!await NotificationService.canScheduleExactAlarms()) {
      await NotificationService.requestExactAlarmsPermission();
    }
    if (!context.mounted) return;
    await settings.setNotificationsEnabled(true);
    unawaited(AppPermissions.refresh());
  }
}

Future<void> _editOfficialChannel(
  BuildContext context,
  SettingsProvider settings,
) async {
  final l10n = AppLocalizations.of(context);
  final controller = TextEditingController(
    text: settings.officialChannelBaseUrl,
  );
  String? errorText;
  final saved = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(l10n.officialChannelDialogTitle),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.officialChannelDialogHelp,
                style: const TextStyle(fontSize: 12.5, height: 1.4),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: l10n.officialChannelTitle,
                  hintText: l10n.officialChannelHint,
                  errorText: errorText,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => setState(() {
              controller.text = '';
              errorText = null;
            }),
            child: Text(l10n.officialChannelUseGitHub),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (!OfficialChannel.isValidBaseUrl(value)) {
                setState(() => errorText = l10n.officialChannelInvalid);
                return;
              }
              Navigator.of(dialogContext).pop(true);
            },
            child: Text(l10n.save),
          ),
        ],
      ),
    ),
  );
  if (saved == true) {
    await settings.setOfficialChannelBaseUrl(controller.text);
  }
  controller.dispose();
}

/// Top card: the master switch, with the latest state and what changing it
/// does. It replaces the old always-visible info banner.
class _MasterCard extends StatelessWidget {
  final bool enabled;
  final ValueChanged<bool> onChanged;

  const _MasterCard({required this.enabled, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Container(
        padding: const EdgeInsets.all(16),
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
                  enabled
                      ? Icons.notifications_active_outlined
                      : Icons.notifications_off_outlined,
                  size: 22,
                  color: colors.textSecondary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.notifications,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.notificationsToggleAllSubtitle,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Switch(
                  value: enabled,
                  onChanged: onChanged,
                  activeThumbColor: colors.accent,
                  activeTrackColor: colors.accent.withValues(alpha: 0.5),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: colors.hairline)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 15,
                    color: colors.textTertiary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.notificationsApplyHint,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.4,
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
    );
  }
}

class _TestNotificationTile extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _TestNotificationTile({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(BrainRadius.scale(12)),
            ),
          ),
          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
          label: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

class _DailySummaryTimeTile extends StatelessWidget {
  final TimeOfDay time;
  final ValueChanged<TimeOfDay> onChanged;

  const _DailySummaryTimeTile({required this.time, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.dailySummaryTime,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 10),
        _TimeButton(
          label: l10n.hourLabel,
          time: time,
          onTap: () async {
            final picked = await showAppTimePicker(
              context: context,
              initialTime: time,
            );
            if (picked != null) onChanged(picked);
          },
        ),
      ],
    );
    if (SettingsGroup.isGrouped(context)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: content,
      );
    }
    return SettingsCard(child: content);
  }
}

class _NotificationSection extends StatelessWidget {
  final bool enabled;
  final Widget child;

  const _NotificationSection({required this.enabled, required this.child});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !enabled,
      child: Opacity(opacity: enabled ? 1.0 : 0.4, child: child),
    );
  }
}

class _ReminderMinutesPicker extends StatelessWidget {
  final int minutes;
  final ValueChanged<int> onChanged;

  /// Label for a default outside the preset list. Only reachable through
  /// imported settings; the presets keep their hand-picked labels.
  String _minutesLabel(int minutes, AppLocalizations l10n) {
    if (minutes < 60) return l10n.minutesCount(minutes);
    final hours = minutes ~/ 60;
    if (hours == 1) return l10n.oneHour;
    return l10n.hoursCount(hours);
  }

  const _ReminderMinutesPicker({
    required this.minutes,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    const presets = [5, 10, 15, 30, 60, 120, 1440];
    final options = [
      (5, l10n.minutesCount(5)),
      (10, l10n.minutesCount(10)),
      (15, l10n.minutesCount(15)),
      (30, l10n.minutesCount(30)),
      (60, l10n.oneHour),
      (120, l10n.hoursCount(2)),
      (1440, l10n.oneDay),
      // The stored default comes from settings (possibly an import), not just
      // this list: the dropdown throws when its value has no item.
      if (!presets.contains(minutes)) (minutes, _minutesLabel(minutes, l10n)),
    ];

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.defaultReminder,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          l10n.defaultReminderSubtitle,
          style: TextStyle(
            fontSize: 12,
            height: 1.35,
            color: colors.textTertiary,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.only(left: 2, right: 2),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.hairline)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: minutes,
              isExpanded: true,
              dropdownColor: colors.card,
              icon: Icon(
                Icons.expand_more_rounded,
                size: 20,
                color: colors.textTertiary,
              ),
              // A bare TextStyle drops the app font family chosen in
              // Settings; take it from the theme, like the other dropdowns.
              style:
                  (Theme.of(context).textTheme.bodyMedium ?? const TextStyle())
                      .copyWith(
                        color: colors.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                      ),
              items: options
                  .map((o) => DropdownMenuItem(value: o.$1, child: Text(o.$2)))
                  .toList(),
              onChanged: (v) {
                if (v != null) onChanged(v);
              },
            ),
          ),
        ),
      ],
    );
    if (SettingsGroup.isGrouped(context)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: content,
      );
    }
    return SettingsCard(child: content);
  }
}

class _TimeRangePicker extends StatelessWidget {
  final TimeOfDay start;
  final TimeOfDay end;
  final ValueChanged<TimeOfDay> onStartChanged;
  final ValueChanged<TimeOfDay> onEndChanged;

  const _TimeRangePicker({
    required this.start,
    required this.end,
    required this.onStartChanged,
    required this.onEndChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.muteBetween,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _TimeButton(
                label: l10n.startTime,
                time: start,
                onTap: () async {
                  final picked = await showAppTimePicker(
                    context: context,
                    initialTime: start,
                  );
                  if (picked != null) onStartChanged(picked);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Icon(
                Icons.arrow_forward_rounded,
                color: colors.textTertiary,
                size: 18,
              ),
            ),
            Expanded(
              child: _TimeButton(
                label: l10n.endTime,
                time: end,
                onTap: () async {
                  final picked = await showAppTimePicker(
                    context: context,
                    initialTime: end,
                  );
                  if (picked != null) onEndChanged(picked);
                },
              ),
            ),
          ],
        ),
      ],
    );
    if (SettingsGroup.isGrouped(context)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: content,
      );
    }
    return SettingsCard(child: content);
  }
}

class _ExactAlarmTile extends StatefulWidget {
  const _ExactAlarmTile();

  @override
  State<_ExactAlarmTile> createState() => _ExactAlarmTileState();
}

class _ExactAlarmTileState extends State<_ExactAlarmTile>
    with WidgetsBindingObserver {
  bool? _granted;
  bool _requesting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final granted = await NotificationService.canScheduleExactAlarms();
    if (!mounted) return;
    final becameGranted = _granted == false && granted;
    setState(() => _granted = granted);
    unawaited(AppPermissions.refresh());
    // Pending reminders were scheduled inexactly while access was missing.
    if (becameGranted) {
      context.read<SettingsProvider>().rescheduleNotifications();
    }
  }

  Future<void> _request() async {
    if (_requesting) return;
    setState(() => _requesting = true);
    await NotificationService.requestExactAlarmsPermission();
    await _refresh();
    if (mounted) setState(() => _requesting = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final granted = _granted;
    return SettingsTile(
      icon: Icons.alarm_rounded,
      title: l10n.notificationsExactAlarmsTitle,
      subtitle: granted == null
          ? l10n.notificationsExactAlarmsChecking
          : granted
          ? l10n.notificationsExactAlarmsEnabled
          : l10n.notificationsExactAlarmsDisabled,
      onTap: granted == false && !_requesting ? _request : null,
      trailing: _requesting
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(
              granted == true
                  ? Icons.check_circle_rounded
                  : Icons.chevron_right_rounded,
              color: granted == true ? colors.accent : colors.textTertiary,
            ),
    );
  }
}

class _NotificationsMessages extends StatefulWidget {
  final bool notificationsEnabled;

  const _NotificationsMessages({required this.notificationsEnabled});

  @override
  State<_NotificationsMessages> createState() => _NotificationsMessagesState();
}

class _NotificationsMessagesState extends State<_NotificationsMessages> {
  bool _disabledDismissed = false;

  @override
  void didUpdateWidget(_NotificationsMessages oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.notificationsEnabled && widget.notificationsEnabled) {
      _disabledDismissed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FixedMessageStack(
      messages: [
        if (!widget.notificationsEnabled && !_disabledDismissed)
          FixedMessage(
            type: NotificationType.warning,
            title: l10n.notificationsDisabledTitle,
            message: l10n.notificationsDisabledBanner,
            onClose: () => setState(() => _disabledDismissed = true),
          ),
      ],
    );
  }
}

class _TimeButton extends StatelessWidget {
  final String label;
  final TimeOfDay time;
  final VoidCallback onTap;

  const _TimeButton({
    required this.label,
    required this.time,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final label24 = DateTime(2000, 1, 1, time.hour, time.minute);
    final timeText = FormatPrefs.formatTime(label24);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: colors.surface.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: colors.textTertiary,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              timeText,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
                color: colors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
