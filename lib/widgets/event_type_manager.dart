// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../models/event_type_config.dart';
import '../providers/event_type_configs_provider.dart';
import '../utils/event_type_labels.dart';
import '../utils/format_prefs.dart';
import '../utils/haptic_helper.dart';
import 'field_error_text.dart';
import '../utils/notification_service_v2.dart';
import 'keyboard_aware_padding.dart';
import 'load_error_screen.dart';
import 'color_spectrum_picker.dart';
import '../utils/app_pickers.dart';
import 'app_chrome.dart';

class EventTypeManager {
  static Future<void> show(BuildContext context) {
    final colors = BrainColors.of(context);
    return showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => const _EventTypeManagerSheet(),
    );
  }
}

class _EventTypeManagerSheet extends StatefulWidget {
  const _EventTypeManagerSheet();
  @override
  State<_EventTypeManagerSheet> createState() => _EventTypeManagerSheetState();
}

class _EventTypeManagerSheetState extends State<_EventTypeManagerSheet> {
  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            children: [
              _handleBar(),
              const SizedBox(height: 16),
              _header(),
              const SizedBox(height: 20),
              Expanded(
                child: Stack(
                  children: [
                    Consumer<EventTypeConfigsProvider>(
                      builder: (context, provider, _) {
                        // The configs load during bootstrap; if that read failed the
                        // sheet would otherwise show "no types" with no way back.
                        if (provider.loadFailed) {
                          return LoadErrorView(
                            compact: true,
                            onRetry: () => provider.loadConfigs(),
                          );
                        }
                        final builtIn = provider.allConfigs
                            .where((c) => c.isBuiltIn)
                            .toList();

                        return ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.only(bottom: 24),
                          children: [
                            _sectionTitle(
                              AppLocalizations.of(
                                context,
                              ).eventTypeSectionPredefined.toUpperCase(),
                            ),
                            const SizedBox(height: 8),
                            ...builtIn.map(
                              (c) => _ConfigTile(
                                config: c,
                                onTap: () => _edit(c),
                                onDelete: builtIn.length > 1
                                    ? () => _delete(c)
                                    : null,
                              ),
                            ),
                            if (builtIn.isEmpty) _emptyState(),
                            const SizedBox(height: 16),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _handleBar() {
    final colors = BrainColors.of(context);
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: colors.border,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _header() {
    final colors = BrainColors.of(context);
    return Row(
      children: [
        Icon(Icons.category_outlined, size: 22, color: colors.textPrimary),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            AppLocalizations.of(context).eventTypeManageTitle,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
        ),
        const Spacer(),
        IconButton(
          tooltip: AppLocalizations.of(context).eventTypeResetDefaults,
          onPressed: _restore,
          icon: Icon(
            Icons.restore_rounded,
            size: 19,
            color: colors.textSecondary,
          ),
        ),
        Semantics(
          button: true,
          label: AppLocalizations.of(context).close,
          child: GestureDetector(
            onTap: () {
              final navigator = Navigator.of(context);
              if (navigator.canPop()) navigator.pop();
            },
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.close, size: 18, color: colors.textSecondary),
            ),
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(String label) {
    final colors = BrainColors.of(context);
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: colors.textTertiary,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }

  Widget _emptyState() {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.add_circle_outline,
              size: 32,
              color: colors.textTertiary.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 10),
            Text(
              AppLocalizations.of(context).eventTypeEmpty,
              style: TextStyle(fontSize: 13, color: colors.textTertiary),
            ),
          ],
        ),
      ),
    );
  }

  void _delete(EventTypeConfig config) async {
    final colors = BrainColors.of(context);
    final provider = context.read<EventTypeConfigsProvider>();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.card,
        title: Text(
          AppLocalizations.of(context).eventTypeDeleteTitle,
          style: TextStyle(color: colors.textPrimary),
        ),
        content: Text(
          AppLocalizations.of(context).eventTypeDeleteConfirm(config.name),
          style: TextStyle(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: colors.textSecondary),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: colors.red,
              foregroundColor: BrainColors.readableOn(colors.red),
            ),
            child: Text(AppLocalizations.of(context).delete),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      final deleted = await provider.deleteConfig(config.id);
      if (!deleted || !mounted) return;
      showSuccessNotification(
        AppLocalizations.of(context).eventTypeDeleted,
        actionLabel: AppLocalizations.of(context).undo,
        onAction: () {
          unawaited(provider.restoreConfig(config));
        },
      );
      HapticHelper.medium();
    }
  }

  void _edit(EventTypeConfig config) {
    Navigator.push(
      context,
      appChromeRoute(builder: (_) => _EventTypeConfigScreen(config: config)),
    );
  }

  void _restore() async {
    final colors = BrainColors.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.card,
        title: Text(
          AppLocalizations.of(context).eventTypeResetTitle,
          style: TextStyle(color: colors.textPrimary),
        ),
        content: Text(
          AppLocalizations.of(context).eventTypeResetWarning,
          style: TextStyle(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: colors.textSecondary),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(context).resetLayout),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      final provider = context.read<EventTypeConfigsProvider>();
      final previousConfigs = List<EventTypeConfig>.from(provider.allConfigs);
      final restored = await provider.restoreDefaults();
      if (!restored || !mounted) return;
      showSuccessNotification(
        AppLocalizations.of(context).eventTypeDefaultsRestored,
        actionLabel: AppLocalizations.of(context).undo,
        onAction: () {
          unawaited(provider.restoreConfigurations(previousConfigs));
        },
      );
      HapticHelper.medium();
    }
  }
}

class _ConfigTile extends StatelessWidget {
  final EventTypeConfig config;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  const _ConfigTile({required this.config, required this.onTap, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(config.resolvedIcon, size: 20, color: config.color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        eventTypeDisplayName(l10n, config),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      if (config.description.isNotEmpty)
                        Text(
                          eventTypeDisplayDescription(l10n, config),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.textTertiary,
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: config.notificationsEnabled
                        ? colors.textPrimary.withValues(alpha: 0.1)
                        : colors.textTertiary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    config.notificationsEnabled
                        ? Icons.notifications_active
                        : Icons.notifications_off,
                    size: 16,
                    color: config.notificationsEnabled
                        ? colors.textPrimary
                        : colors.textTertiary,
                  ),
                ),
                if (onDelete != null) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: l10n.delete,
                    icon: Icon(
                      Icons.delete_outline,
                      size: 18,
                      color: colors.red,
                    ),
                    onPressed: onDelete,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: colors.textTertiary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EventTypeConfigScreen extends StatefulWidget {
  final EventTypeConfig config;
  const _EventTypeConfigScreen({required this.config});
  @override
  State<_EventTypeConfigScreen> createState() => _EventTypeConfigScreenState();
}

class _EventTypeConfigScreenState extends State<_EventTypeConfigScreen> {
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final _nameFieldKey = GlobalKey<State<TextField>>();
  final _nameFocus = FocusNode();
  bool _saving = false;
  String? _nameError;
  bool _notificationsEnabled = true;
  int _defaultReminderMinutes = 30;
  NotificationTiming _defaultTiming = NotificationTiming.minutesBefore;
  NotificationSound _notificationSound = NotificationSound.default_;
  bool _respectQuietHours = true;
  List<int> _additionalReminders = [];
  bool _remindOnDay = false;
  int _remindOnDayHour = 9;
  int _colorValue = 0xFF000000;
  int _iconCodePoint = 0;

  @override
  void initState() {
    super.initState();
    final c = widget.config;
    _nameController.text = c.name;
    _nameController.addListener(() {
      if (_nameError != null) setState(() => _nameError = null);
    });
    _descController.text = c.description;
    _notificationsEnabled = c.notificationsEnabled;
    _defaultReminderMinutes = c.defaultReminderMinutes;
    _defaultTiming = c.defaultTiming;
    _notificationSound = c.notificationSound;
    _respectQuietHours = c.respectQuietHours;
    _additionalReminders = List.from(c.additionalReminders);
    _remindOnDay = c.remindOnDay;
    _remindOnDayHour = c.remindOnDayHour;
    _colorValue = c.colorValue;
    _iconCodePoint = c.iconCodePoint;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final l10n = AppLocalizations.of(context);
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = l10n.titleRequired);
      revealValidationError(_nameFieldKey, focusNode: _nameFocus);
      return;
    }
    final provider = context.read<EventTypeConfigsProvider>();
    final duplicate = provider.allConfigs.any(
      (c) =>
          c.id != widget.config.id &&
          c.name.toLowerCase() == name.toLowerCase(),
    );
    if (duplicate) {
      setState(() => _nameError = l10n.eventTypeNameDuplicate);
      revealValidationError(_nameFieldKey, focusNode: _nameFocus);
      return;
    }
    setState(() => _saving = true);
    final saved = await provider.updateConfig(
      widget.config.copyWith(
        name: name,
        icon: '',
        useIcon: true,
        iconCodePoint: _iconCodePoint,
        colorValue: _colorValue,
        description: _descController.text.trim(),
        notificationsEnabled: _notificationsEnabled,
        defaultReminderMinutes: _defaultReminderMinutes,
        defaultTiming: _defaultTiming,
        notificationSound: _notificationSound,
        respectQuietHours: _respectQuietHours,
        additionalReminders: List.from(_additionalReminders),
        remindOnDay: _remindOnDay,
        remindOnDayHour: _remindOnDayHour,
      ),
    );
    if (!mounted) return;
    if (!saved) {
      setState(() => _saving = false);
      return;
    }
    // Never pop a Navigator whose history is already empty (e.g. when a
    // duplicate save or a system back arrives during the async persist).
    final navigator = Navigator.of(context);
    if (navigator.canPop()) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        backgroundColor: colors.scaffoldBackground,
        appBar: AppBar(
          title: Text(
            l10n.eventTypeEditTitle,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: _saving ? null : _save,
              child: Text(
                l10n.save,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: colors.accentText,
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: KeyboardAwarePadding(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 48),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _card(
                    children: [
                      Row(
                        children: [
                          Tooltip(
                            message: l10n.eventTypeChooseIcon,
                            child: GestureDetector(
                              onTap: _showMaterialIconPicker,
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: colors.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: colors.border),
                                ),
                                child: Icon(
                                  EventTypeConfig.iconForCodePoint(
                                    _iconCodePoint,
                                  ),
                                  size: 32,
                                  color: Color(_colorValue),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: KeyedSubtree(
                              key: _nameFieldKey,
                              child: TextField(
                                focusNode: _nameFocus,
                                selectAllOnFocus: false,
                                textInputAction: TextInputAction.next,
                                controller: _nameController,
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: colors.textPrimary,
                                ),
                                decoration: validationErrorDecoration(
                                  context,
                                  InputDecoration(
                                    hintText: l10n.eventTypeNameHint,
                                    hintStyle: TextStyle(
                                      fontSize: 20,
                                      color: colors.textTertiary,
                                    ),
                                    filled: true,
                                    fillColor: colors.surface,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 14,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(
                                        color: colors.border,
                                      ),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(
                                        color: colors.border,
                                      ),
                                    ),
                                  ),
                                  _nameError,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        selectAllOnFocus: false,
                        textInputAction: TextInputAction.done,
                        controller: _descController,
                        style: TextStyle(
                          fontSize: 14,
                          color: colors.textSecondary,
                        ),
                        decoration: InputDecoration(
                          hintText: l10n.eventTypeDescriptionHint,
                          hintStyle: TextStyle(
                            fontSize: 14,
                            color: colors.textTertiary,
                          ),
                          filled: true,
                          fillColor: colors.surface,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: colors.border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: colors.border),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _settingRow(
                    icon: Icons.palette_outlined,
                    label: l10n.color,
                    trailing: Tooltip(
                      message: l10n.eventTypeChooseColor,
                      child: GestureDetector(
                        onTap: () async {
                          final color = await showDialog<int>(
                            context: context,
                            builder: (_) =>
                                _ColorPickerDialog(initialColor: _colorValue),
                          );
                          if (color != null)
                            setState(() => _colorValue = color);
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: Color(_colorValue),
                                shape: BoxShape.circle,
                                border: Border.all(color: colors.border),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: colors.textTertiary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _card(
                    title: l10n.notifications,
                    children: [
                      _toggleRow(
                        icon: Icons.notifications_outlined,
                        label: l10n.eventTypeNotificationsEnabled,
                        value: _notificationsEnabled,
                        onChanged: (v) =>
                            setState(() => _notificationsEnabled = v),
                      ),
                      if (_notificationsEnabled) ...[
                        const SizedBox(height: 4),
                        Divider(height: 20, color: colors.border),
                        // The lead time below is the value the scheduler uses.
                        // `defaultTiming` remains in the stored model for backup
                        // compatibility but is no longer exposed as a control that
                        // appears to change the schedule but does not.
                        _pickRow(
                          icon: Icons.timer_outlined,
                          label: l10n.eventTypeLeadTime,
                          value: _minutesLabel(_defaultReminderMinutes),
                          onTap: () => _pickOption(
                            _defaultReminderMinutes,
                            [0, 5, 10, 15, 30, 60, 120, 1440, 2880, 10080],
                            _minutesLabel,
                            (v) => setState(() => _defaultReminderMinutes = v),
                          ),
                        ),
                        _pickRow(
                          icon: Icons.volume_up_outlined,
                          label: l10n.eventTypeSound,
                          value: _soundLabel(_notificationSound),
                          onTap: () => _pickOption(
                            _notificationSound,
                            NotificationSound.values,
                            _soundLabel,
                            (v) => setState(() => _notificationSound = v),
                          ),
                        ),
                        Divider(height: 20, color: colors.border),
                        _toggleRow(
                          icon: Icons.bedtime_outlined,
                          label: l10n.eventTypeRespectQuietHours,
                          value: _respectQuietHours,
                          onChanged: (v) =>
                              setState(() => _respectQuietHours = v),
                        ),
                        _toggleRow(
                          icon: Icons.wb_sunny_outlined,
                          label: l10n.eventTypeRemindSameDay,
                          value: _remindOnDay,
                          onChanged: (v) => setState(() => _remindOnDay = v),
                        ),
                        if (_remindOnDay)
                          _pickRow(
                            icon: Icons.access_time,
                            label: l10n.hourLabel,
                            value: FormatPrefs.formatTime(
                              DateTime(2000, 1, 1, _remindOnDayHour),
                            ),
                            onTap: () async {
                              final picked = await showAppTimePicker(
                                context: context,
                                initialTime: TimeOfDay(
                                  hour: _remindOnDayHour,
                                  minute: 0,
                                ),
                              );
                              if (picked != null) {
                                setState(() => _remindOnDayHour = picked.hour);
                              }
                            },
                          ),
                        Divider(height: 20, color: colors.border),
                        Row(
                          children: [
                            Icon(
                              Icons.add_alert_outlined,
                              size: 18,
                              color: colors.textTertiary,
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                l10n.eventTypeAdditionalReminders,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: colors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ..._additionalReminders.asMap().entries.map(
                          (e) => Padding(
                            padding: const EdgeInsets.only(left: 28, bottom: 4),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.notifications,
                                  size: 16,
                                  color: colors.textTertiary,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    _minutesLabel(e.value),
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                IconButton(
                                  tooltip: l10n.close,
                                  icon: Icon(
                                    Icons.close,
                                    size: 16,
                                    color: colors.red,
                                  ),
                                  onPressed: () => setState(
                                    () => _additionalReminders.removeAt(e.key),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _addAdditionalReminder,
                          icon: Icon(Icons.add, size: 16),
                          label: Text(
                            l10n.goalAdd,
                            style: TextStyle(fontSize: 13),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: colors.accentText,
                            padding: const EdgeInsets.only(left: 28),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 48),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card({String? title, required List<Widget> children}) {
    final colors = BrainColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Text(
              title.toUpperCase(),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: colors.textTertiary,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 14),
          ],
          ...children,
        ],
      ),
    );
  }

  Widget _settingRow({
    required IconData icon,
    required String label,
    required Widget trailing,
  }) {
    final colors = BrainColors.of(context);
    return Row(
      children: [
        Icon(icon, size: 18, color: colors.textTertiary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 14, color: colors.textSecondary),
          ),
        ),
        trailing,
      ],
    );
  }

  Widget _toggleRow({
    required IconData icon,
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: colors.textTertiary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 14, color: colors.textSecondary),
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeTrackColor: colors.textPrimary.withValues(alpha: 0.4),
            activeThumbColor: colors.textPrimary,
          ),
        ],
      ),
    );
  }

  Widget _pickRow({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: GestureDetector(
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon, size: 18, color: colors.textTertiary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: 14, color: colors.textSecondary),
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: colors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }

  void _showMaterialIconPicker() {
    final colors = BrainColors.of(context);
    final icons = EventTypeConfig.iconChoices;
    _showPicker(
      title: AppLocalizations.of(context).eventTypeChooseIcon,
      buildContent: (sheetContext) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: List.generate(icons.length, (i) {
          final icon = icons[i];
          final sel = icon.codePoint == _iconCodePoint;
          return Semantics(
            button: true,
            label: AppLocalizations.of(context).eventTypeChooseIcon,
            child: GestureDetector(
              onTap: () {
                setState(() => _iconCodePoint = icon.codePoint);
                Navigator.pop(sheetContext);
              },
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: sel
                      ? colors.textPrimary.withValues(alpha: 0.1)
                      : colors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: sel
                        ? colors.textPrimary.withValues(alpha: 0.4)
                        : colors.border,
                  ),
                ),
                child: Center(
                  child: Icon(
                    icon,
                    size: 22,
                    color: sel ? colors.textPrimary : colors.textSecondary,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  void _pickOption<T>(
    T current,
    List<T> options,
    String Function(T) label,
    ValueChanged<T> onPicked,
  ) {
    final colors = BrainColors.of(context);
    _showPicker(
      buildContent: (sheetContext) => Column(
        children: options.map((opt) {
          final sel = opt == current;
          return ListTile(
            leading: Icon(
              sel ? Icons.radio_button_checked : Icons.radio_button_off,
              color: sel ? colors.textPrimary : colors.textTertiary,
              size: 20,
            ),
            title: Text(
              label(opt),
              style: TextStyle(
                fontSize: 15,
                fontWeight: sel ? FontWeight.w600 : FontWeight.w400,
                color: sel ? colors.textPrimary : colors.textSecondary,
              ),
            ),
            onTap: () {
              onPicked(opt);
              Navigator.pop(sheetContext);
            },
          );
        }).toList(),
      ),
    );
  }

  void _addAdditionalReminder() {
    final colors = BrainColors.of(context);
    const options = [5, 10, 15, 30, 60, 120, 1440, 2880, 10080];
    _showPicker(
      title: AppLocalizations.of(context).eventTypeAddReminder,
      buildContent: (sheetContext) => Column(
        children: options.map((opt) {
          return ListTile(
            title: Text(
              _minutesLabel(opt),
              style: TextStyle(fontSize: 15, color: colors.textSecondary),
            ),
            onTap: () {
              setState(() {
                if (!_additionalReminders.contains(opt)) {
                  _additionalReminders.add(opt);
                  _additionalReminders.sort();
                }
              });
              Navigator.pop(sheetContext);
            },
          );
        }).toList(),
      ),
    );
  }

  void _showPicker({
    String? title,
    required Widget Function(BuildContext sheetContext) buildContent,
  }) {
    final colors = BrainColors.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              if (title != null) ...[
                const SizedBox(height: 16),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
              ] else
                const SizedBox(height: 16),
              Flexible(child: SingleChildScrollView(child: buildContent(ctx))),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  String _minutesLabel(int m) {
    final l10n = AppLocalizations.of(context);
    if (m == 0) return l10n.reminderAtTime;
    if (m < 60) return '$m min';
    if (m < 1440) return '${m ~/ 60} h';
    final days = m ~/ 1440;
    return days == 1
        ? l10n.eventTypeDurationOneDay
        : l10n.eventTypeDurationDays(days);
  }

  String _soundLabel(NotificationSound s) {
    final l10n = AppLocalizations.of(context);
    switch (s) {
      case NotificationSound.default_:
        return l10n.eventTypeSoundDefault;
      case NotificationSound.silent:
        return l10n.eventTypeSoundSilent;
      case NotificationSound.vibration:
        return l10n.eventTypeSoundVibration;
      case NotificationSound.ringtone:
        return l10n.eventTypeSoundRingtone;
    }
  }
}

class _ColorPickerDialog extends StatefulWidget {
  final int initialColor;
  const _ColorPickerDialog({this.initialColor = 0xFF000000});
  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late int _selectedColor;

  static const _colors = [
    0xFFE91E63,
    0xFF2196F3,
    0xFF7C3AED,
    0xFFF59E0B,
    0xFF10B981,
    0xFFEF4444,
    0xFF6366F1,
    0xFFF97316,
    0xFFEC4899,
    0xFF6B7280,
    0xFF8B5CF6,
    0xFF06B6D4,
    0xFF84CC16,
    0xFF14B8A6,
    0xFFF43F5E,
    0xFF3B82F6,
    0xFFA855F7,
    0xFFEAB308,
    0xFF22C55E,
    0xFF64748B,
  ];

  @override
  void initState() {
    super.initState();
    _selectedColor = widget.initialColor;
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return AlertDialog(
      backgroundColor: colors.card,
      title: Text(
        AppLocalizations.of(context).eventTypeChooseColor,
        style: TextStyle(color: colors.textPrimary),
      ),
      content: SingleChildScrollView(
        child: ColorChoicePicker(
          values: _colors,
          selectedValue: _selectedColor,
          size: 40,
          title: AppLocalizations.of(context).eventTypeChooseColor,
          onChanged: (color) => setState(() => _selectedColor = color),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            AppLocalizations.of(context).cancel,
            style: TextStyle(color: colors.textSecondary),
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _selectedColor),
          child: Text(AppLocalizations.of(context).eventTypeSelect),
        ),
      ],
    );
  }
}
