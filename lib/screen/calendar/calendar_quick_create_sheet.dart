// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/event.dart';
import '../../providers/events_provider.dart';
import '../../utils/event_type_labels.dart';
import '../../utils/format_prefs.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/notification_service_v2.dart';

class _QuickCreateMoreOptions {
  const _QuickCreateMoreOptions({
    required this.title,
    required this.start,
    required this.end,
    required this.allDay,
  });

  final String title;
  final DateTime start;
  final DateTime end;
  final bool allDay;
}

/// Opens a compact bottom-sheet event creator. Creating the event stays in
/// place; "More options" hands the same draft to the full EventDetailScreen.
Future<void> showCalendarQuickCreateSheet(
  BuildContext context, {
  required DateTime start,
  required DateTime end,
  bool allDay = false,
}) async {
  final colors = BrainColors.of(context);
  final result = await showModalBottomSheet<_QuickCreateMoreOptions>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: colors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (_) => CalendarQuickCreateSheet(
      start: start,
      end: end,
      allDay: allDay,
    ),
  );
  if (result == null || !context.mounted) return;
  final args = <String, Object?>{
    'prefillDate': DateTime(
      result.start.year,
      result.start.month,
      result.start.day,
    ),
  };
  if (result.allDay) {
    args['prefillAllDay'] = true;
  } else {
    args['prefillTime'] = TimeOfDay.fromDateTime(result.start);
    args['prefillEndTime'] = TimeOfDay.fromDateTime(result.end);
  }
  if (result.title.isNotEmpty) {
    args['prefillTitle'] = result.title;
  }
  await Navigator.pushNamed(context, '/event', arguments: args);
}

class CalendarQuickCreateSheet extends StatefulWidget {
  const CalendarQuickCreateSheet({
    super.key,
    required this.start,
    required this.end,
    this.allDay = false,
  });

  final DateTime start;
  final DateTime end;
  final bool allDay;

  @override
  State<CalendarQuickCreateSheet> createState() =>
      _CalendarQuickCreateSheetState();
}

class _CalendarQuickCreateSheetState extends State<CalendarQuickCreateSheet> {
  late DateTime _start;
  late DateTime _end;
  late bool _allDay;
  final _titleController = TextEditingController();
  EventType _eventType = EventType.other;
  String? _titleError;
  String? _rangeError;
  bool _saving = false;

  static const _quickTypes = [
    EventType.other,
    EventType.meeting,
    EventType.appointment,
    EventType.personal,
    EventType.reminder,
    EventType.birthday,
    EventType.social,
    EventType.travel,
    EventType.health,
    EventType.holiday,
  ];

  @override
  void initState() {
    super.initState();
    _allDay = widget.allDay;
    if (_allDay) {
      _start = DateTime(
        widget.start.year,
        widget.start.month,
        widget.start.day,
        0,
        1,
      );
      _end = DateTime(
        widget.start.year,
        widget.start.month,
        widget.start.day,
        23,
        59,
      );
    } else {
      _start = widget.start;
      _end = widget.end.isAfter(widget.start)
          ? widget.end
          : widget.start.add(const Duration(hours: 1));
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pickTime({required bool start}) async {
    final current = start ? _start : _end;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (start) {
        _start = DateTime(
          _start.year,
          _start.month,
          _start.day,
          picked.hour,
          picked.minute,
        );
        if (!_end.isAfter(_start)) {
          _end = _start.add(const Duration(hours: 1));
        }
      } else {
        var candidate = DateTime(
          _start.year,
          _start.month,
          _start.day,
          picked.hour,
          picked.minute,
        );
        if (!candidate.isAfter(_start)) {
          candidate = candidate.add(const Duration(days: 1));
        }
        _end = candidate;
      }
      _rangeError = null;
    });
  }

  void _toggleAllDay(bool value) {
    setState(() {
      _allDay = value;
      _rangeError = null;
      if (value) {
        _start = DateTime(_start.year, _start.month, _start.day, 0, 1);
        _end = DateTime(_start.year, _start.month, _start.day, 23, 59);
      } else {
        _start = DateTime(_start.year, _start.month, _start.day, 9);
        _end = DateTime(_start.year, _start.month, _start.day, 10);
      }
    });
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = l10n.titleRequired);
      return;
    }
    if (!_allDay && !_end.isAfter(_start)) {
      setState(() => _rangeError = l10n.eventEndBeforeStart);
      return;
    }
    setState(() {
      _titleError = null;
      _rangeError = null;
      _saving = true;
    });
    final result = await context.read<EventsProvider>().addEvent(
      title: title,
      startDate: _start,
      endDate: _end,
      allDay: _allDay,
      eventType: _eventType,
    );
    if (!mounted) return;
    if (result.isSuccess) {
      HapticHelper.medium();
      showSuccessNotification(l10n.itemCreated);
      Navigator.of(context).pop();
    } else {
      setState(() => _saving = false);
      showErrorDialog(l10n.errorOccurred);
    }
  }

  void _openMoreOptions() {
    Navigator.of(context).pop(
      _QuickCreateMoreOptions(
        title: _titleController.text.trim(),
        start: _start,
        end: _end,
        allDay: _allDay,
      ),
    );
  }

  String _rangeLabel() {
    if (_allDay) {
      return FormatPrefs.formatDate(_start);
    }
    final sameDay =
        _start.year == _end.year &&
        _start.month == _end.month &&
        _start.day == _end.day;
    if (sameDay) {
      return '${FormatPrefs.formatDate(_start)} · '
          '${FormatPrefs.formatTime(_start)} – ${FormatPrefs.formatTime(_end)}';
    }
    return '${FormatPrefs.formatDateTime(_start)} – '
        '${FormatPrefs.formatDateTime(_end)}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colors.accentContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.event_available_rounded,
                      size: 22,
                      color: colors.accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.newEvent,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _rangeLabel(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: colors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: l10n.cancel,
                    icon: Icon(Icons.close_rounded, color: colors.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('calendar-quick-create-title'),
                controller: _titleController,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
                onChanged: (_) {
                  if (_titleError != null) setState(() => _titleError = null);
                },
                decoration: InputDecoration(
                  hintText: l10n.eventTitleHint,
                  errorText: _titleError,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                ),
              ),
              if (!_allDay) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _TimeField(
                        label: l10n.startTime,
                        value: FormatPrefs.formatTime(_start),
                        onTap: () => _pickTime(start: true),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: colors.textTertiary,
                      ),
                    ),
                    Expanded(
                      child: _TimeField(
                        label: l10n.endTime,
                        value: FormatPrefs.formatTime(_end),
                        onTap: () => _pickTime(start: false),
                      ),
                    ),
                  ],
                ),
                if (_rangeError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _rangeError!,
                      style: const TextStyle(
                        color: BrainColors.validationError,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    Icons.wb_sunny_outlined,
                    size: 18,
                    color: colors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.allDay,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  Switch(
                    key: const ValueKey('calendar-quick-create-all-day'),
                    value: _allDay,
                    onChanged: _toggleAllDay,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 34,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _quickTypes.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (context, index) {
                    final type = _quickTypes[index];
                    final selected = type == _eventType;
                    return ChoiceChip(
                      label: Text(eventTypeName(l10n, type)),
                      selected: selected,
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      labelStyle: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? colors.accentText
                            : colors.textSecondary,
                      ),
                      selectedColor: colors.accentContainer,
                      backgroundColor: colors.surface,
                      side: BorderSide(
                        color: selected
                            ? colors.accent.withValues(alpha: 0.45)
                            : colors.border,
                      ),
                      onSelected: (_) {
                        HapticHelper.selection();
                        setState(() => _eventType = type);
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  TextButton(
                    onPressed: _saving ? null : _openMoreOptions,
                    child: Text(l10n.moreOptions),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    key: const ValueKey('calendar-quick-create-save'),
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colors.onAccent,
                            ),
                          )
                        : const Icon(Icons.check_rounded, size: 18),
                    label: Text(l10n.create),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeField extends StatelessWidget {
  const _TimeField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: colors.textTertiary,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
