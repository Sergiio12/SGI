// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/event.dart';
import '../../models/recurrence_rule.dart';
import '../../providers/event_type_configs_provider.dart';
import '../../providers/events_provider.dart';
import '../../utils/external_launcher.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/event_type_labels.dart';
import '../../utils/format_prefs.dart';
import '../../utils/notification_service_v2.dart';
import '../../widgets/entity_gone_view.dart';
import '../../widgets/field_error_text.dart';
import '../../widgets/event_type_manager.dart';
import '../../widgets/load_error_screen.dart';
import '../../widgets/keyboard_aware_padding.dart';
import '../../widgets/map_location_picker.dart';
import '../../utils/app_pickers.dart';

class EventDetailScreen extends StatefulWidget {
  final String? eventId;
  final DateTime? prefillDate;
  final TimeOfDay? prefillTime;
  final TimeOfDay? prefillEndTime;
  final String? prefillTitle;
  final bool prefillAllDay;
  const EventDetailScreen({
    super.key,
    this.eventId,
    this.prefillDate,
    this.prefillTime,
    this.prefillEndTime,
    this.prefillTitle,
    this.prefillAllDay = false,
  });

  @override
  State<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends State<EventDetailScreen> {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _locationController = TextEditingController();
  final _urlController = TextEditingController();

  DateTime _startDate = DateTime.now();
  TimeOfDay _startTime = TimeOfDay.now();
  DateTime? _endDate;
  TimeOfDay? _endTime;
  bool _allDay = false;
  EventType _eventType = EventType.other;
  int _colorValue = 0xFF000000;
  double? _latitude;
  double? _longitude;
  int? _reminderMinutesBefore;

  RecurrenceFrequency? _recurrenceFrequency;
  final _recurrenceIntervalController = TextEditingController(text: '1');
  int _recurrenceEndCondition = 0;
  final _recurrenceCountController = TextEditingController();
  DateTime? _recurrenceEndDate;

  bool _showForm = false;
  String? _titleError;
  String? _dateError;
  String? _recurrenceError;
  final GlobalKey _titleFieldKey = GlobalKey();
  final GlobalKey _dateFieldKey = GlobalKey();
  final GlobalKey _recurrenceFieldKey = GlobalKey();
  bool get _isEditing => widget.eventId != null;

  String _initialTitle = '';
  String _initialDesc = '';
  String _initialLocation = '';
  double? _initialLatitude;
  double? _initialLongitude;
  String _initialUrl = '';
  DateTime _initialStartDate = DateTime.now();
  TimeOfDay _initialStartTime = TimeOfDay.now();
  DateTime? _initialEndDate;
  TimeOfDay? _initialEndTime;
  bool _initialAllDay = false;
  EventType _initialEventType = EventType.other;
  int _initialColorValue = 0xFF000000;
  int? _initialReminderMinutesBefore;
  RecurrenceFrequency? _initialRecurrenceFrequency;
  String _initialRecurrenceInterval = '1';
  int _initialRecurrenceEndCondition = 0;
  String _initialRecurrenceCount = '';
  DateTime? _initialRecurrenceEndDate;
  bool _lastDirty = false;

  bool get _hasUnsavedChanges =>
      _titleController.text != _initialTitle ||
      _descController.text != _initialDesc ||
      _locationController.text != _initialLocation ||
      _latitude != _initialLatitude ||
      _longitude != _initialLongitude ||
      _urlController.text != _initialUrl ||
      _startDate != _initialStartDate ||
      _startTime != _initialStartTime ||
      _endDate != _initialEndDate ||
      _endTime != _initialEndTime ||
      _allDay != _initialAllDay ||
      _eventType != _initialEventType ||
      _colorValue != _initialColorValue ||
      _reminderMinutesBefore != _initialReminderMinutesBefore ||
      _recurrenceFrequency != _initialRecurrenceFrequency ||
      _recurrenceIntervalController.text != _initialRecurrenceInterval ||
      _recurrenceEndCondition != _initialRecurrenceEndCondition ||
      _recurrenceCountController.text != _initialRecurrenceCount ||
      _recurrenceEndDate != _initialRecurrenceEndDate;

  /// Snapshots every editable field so the discard prompt covers date, time,
  /// recurrence and all-day changes too, for new and existing events alike.
  void _captureInitialSnapshot() {
    _initialTitle = _titleController.text;
    _initialDesc = _descController.text;
    _initialLocation = _locationController.text;
    _initialLatitude = _latitude;
    _initialLongitude = _longitude;
    _initialUrl = _urlController.text;
    _initialStartDate = _startDate;
    _initialStartTime = _startTime;
    _initialEndDate = _endDate;
    _initialEndTime = _endTime;
    _initialAllDay = _allDay;
    _initialEventType = _eventType;
    _initialColorValue = _colorValue;
    _initialReminderMinutesBefore = _reminderMinutesBefore;
    _initialRecurrenceFrequency = _recurrenceFrequency;
    _initialRecurrenceInterval = _recurrenceIntervalController.text;
    _initialRecurrenceEndCondition = _recurrenceEndCondition;
    _initialRecurrenceCount = _recurrenceCountController.text;
    _initialRecurrenceEndDate = _recurrenceEndDate;
  }

  void _onFieldChanged() {
    final dirty = _hasUnsavedChanges;
    // Rebuild on every keystroke while dirty: _lastDirty can go stale when a
    // non-text control reverts the form to clean without any typing.
    if (dirty || _lastDirty) {
      _lastDirty = dirty;
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    for (final c in [
      _titleController,
      _descController,
      _locationController,
      _urlController,
    ]) {
      c.addListener(_onFieldChanged);
    }
    if (widget.prefillDate != null) {
      final day = DateTime(
        widget.prefillDate!.year,
        widget.prefillDate!.month,
        widget.prefillDate!.day,
      );
      _startDate = day;
      _endDate = day;
      if (widget.prefillAllDay) {
        _allDay = true;
      } else {
        _startTime = widget.prefillTime ?? _startTime;
        _endTime = widget.prefillEndTime ?? _defaultEndTime();
      }
      final title = widget.prefillTitle?.trim();
      if (title != null && title.isNotEmpty) {
        _titleController.text = title;
      }
    } else if (!_isEditing) {
      // Google Calendar-style default: next full hour, one hour long.
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, now.day, now.hour + 1);
      _startDate = DateTime(start.year, start.month, start.day);
      _endDate = _startDate;
      _startTime = TimeOfDay(hour: start.hour, minute: 0);
      _endTime = _defaultEndTime();
    }
    if (_isEditing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final event = context.read<EventsProvider>().getEventById(
          widget.eventId!,
        );
        if (event != null) {
          setState(() {
            _titleController.text = event.title;
            _descController.text = event.description;
            _locationController.text = event.location;
            _urlController.text = event.url;
            _startDate = event.startDate;
            _startTime = TimeOfDay.fromDateTime(event.startDate);
            _endDate = event.endDate;
            _endTime = event.endDate != null
                ? TimeOfDay.fromDateTime(event.endDate!)
                : null;
            _allDay = event.allDay;
            _eventType = event.eventType;
            _colorValue = event.colorValue;
            _latitude = event.latitude;
            _longitude = event.longitude;
            _reminderMinutesBefore = event.reminderMinutesBefore;
            _recurrenceFrequency = event.recurrence?.frequency;
            _recurrenceIntervalController.text =
                (event.recurrence?.interval ?? 1).toString();
            if (event.recurrence?.count != null) {
              _recurrenceEndCondition = 1;
              _recurrenceCountController.text = event.recurrence!.count
                  .toString();
            } else if (event.recurrence?.endDate != null) {
              _recurrenceEndCondition = 2;
              _recurrenceEndDate = event.recurrence!.endDate;
            }
            _captureInitialSnapshot();
          });
        }
      });
    } else {
      _showForm = true;
      _captureInitialSnapshot();
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _locationController.dispose();
    _urlController.dispose();
    _recurrenceIntervalController.dispose();
    _recurrenceCountController.dispose();
    super.dispose();
  }

  DateTime _combineDateAndTime(DateTime date, TimeOfDay time) =>
      DateTime(date.year, date.month, date.day, time.hour, time.minute);

  /// The end time offered when the user only picks an end date: one hour
  /// after the start, never past the end of the day.
  TimeOfDay _defaultEndTime() {
    final total = _startTime.hour * 60 + _startTime.minute + 60;
    final clamped = total > (23 * 60 + 59) ? (23 * 60 + 59) : total;
    return TimeOfDay(hour: clamped ~/ 60, minute: clamped % 60);
  }

  RecurrenceRule? _buildRecurrence() {
    if (_recurrenceFrequency == null) return null;
    int? count;
    DateTime? endDate;
    if (_recurrenceEndCondition == 1) {
      count = _readNullableInt(_recurrenceCountController.text);
    } else if (_recurrenceEndCondition == 2) {
      endDate = _recurrenceEndDate;
    }
    return RecurrenceRule(
      frequency: _recurrenceFrequency!,
      interval: RecurrenceRule.safeInterval(
        _readNullableInt(_recurrenceIntervalController.text),
      ),
      count: count,
      endDate: endDate,
    );
  }

  Future<bool> _onWillPop() async {
    final colors = BrainColors.of(context);
    if (!_hasUnsavedChanges) return true;
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.card,
        title: Text(AppLocalizations.of(context).diaryUnsavedTitle),
        content: Text(AppLocalizations.of(context).unsavedChangesMessage),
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
            child: Text(AppLocalizations.of(context).discard),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    if (_titleController.text.trim().isEmpty) {
      setState(() => _titleError = l10n.titleRequired);
      revealValidationError(_titleFieldKey);
      return;
    }
    final provider = context.read<EventsProvider>();
    final startDateTime = _allDay
        ? DateTime(_startDate.year, _startDate.month, _startDate.day)
        : _combineDateAndTime(_startDate, _startTime);
    final endDateTime = _allDay
        ? (_endDate != null
              ? DateTime(_endDate!.year, _endDate!.month, _endDate!.day)
              : null)
        : (_endDate != null
              ? _combineDateAndTime(_endDate!, _endTime ?? _defaultEndTime())
              : null);
    if (endDateTime != null && endDateTime.isBefore(startDateTime)) {
      setState(() => _dateError = l10n.eventEndBeforeStart);
      revealValidationError(_dateFieldKey);
      return;
    }
    if (_recurrenceFrequency != null) {
      if (_recurrenceEndCondition == 1) {
        final count = _readNullableInt(_recurrenceCountController.text);
        if (count == null || count < 1) {
          setState(() => _recurrenceError = l10n.recurrenceCountInvalid);
          revealValidationError(_recurrenceFieldKey);
          return;
        }
      } else if (_recurrenceEndCondition == 2) {
        final end = _recurrenceEndDate;
        if (end == null) {
          setState(() => _recurrenceError = l10n.recurrenceEndDateRequired);
          revealValidationError(_recurrenceFieldKey);
          return;
        }
        final startDay = DateTime(
          _startDate.year,
          _startDate.month,
          _startDate.day,
        );
        final endDay = DateTime(end.year, end.month, end.day);
        if (endDay.isBefore(startDay)) {
          setState(() => _recurrenceError = l10n.recurrenceEndDateInvalid);
          revealValidationError(_recurrenceFieldKey);
          return;
        }
      }
    }
    setState(() {
      _dateError = null;
      _recurrenceError = null;
    });
    final recurrence = _buildRecurrence();

    if (_isEditing) {
      final event = provider.getEventById(widget.eventId!);
      if (event == null) return;
      final result = await provider.updateEvent(
        event.copyWith(
          title: _titleController.text.trim(),
          description: _descController.text.trim(),
          startDate: startDateTime,
          endDate: endDateTime,
          clearEndDate: endDateTime == null,
          allDay: _allDay,
          eventType: _eventType,
          location: _locationController.text.trim(),
          clearLocation: _locationController.text.trim().isEmpty,
          latitude: _latitude,
          longitude: _longitude,
          clearLatLng: _latitude == null || _longitude == null,
          url: _urlController.text.trim(),
          clearUrl: _urlController.text.trim().isEmpty,
          colorValue: _colorValue,
          reminderMinutesBefore: _reminderMinutesBefore,
          clearReminder: _reminderMinutesBefore == null,
          recurrence: recurrence,
          clearRecurrence: recurrence == null,
        ),
      );
      if (!result.isSuccess) return;
    } else {
      final result = await provider.addEvent(
        title: _titleController.text.trim(),
        description: _descController.text.trim(),
        startDate: startDateTime,
        endDate: endDateTime,
        allDay: _allDay,
        eventType: _eventType,
        location: _locationController.text.trim(),
        latitude: _latitude,
        longitude: _longitude,
        url: _urlController.text.trim(),
        colorValue: _colorValue,
        reminderMinutesBefore: _reminderMinutesBefore,
        recurrence: recurrence,
      );
      if (!result.isSuccess) return;
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _openInMaps(Event event) async {
    if (event.latitude == null || event.longitude == null) return;
    final url =
        'https://www.google.com/maps/search/?api=1&query=${event.latitude},${event.longitude}';
    final launched = await launchExternalUri(Uri.parse(url));
    if (!launched && mounted) {
      showErrorDialog(AppLocalizations.of(context).aboutLinkFailed);
    }
  }

  Future<void> _openEventUrl(String raw) async {
    final text = raw.trim();
    if (text.isEmpty) return;
    final normalized = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:').hasMatch(text)
        ? text
        : 'https://$text';
    final uri = Uri.tryParse(normalized);
    final launched = uri != null && await launchExternalUri(uri);
    if (!launched && mounted) {
      showErrorDialog(AppLocalizations.of(context).aboutLinkFailed);
    }
  }

  Future<void> _duplicateEvent(Event event) async {
    final eventsProv = context.read<EventsProvider>();
    final result = await eventsProv.duplicateEvent(event.id);
    if (!result.isSuccess || !mounted) return;
    final copy = result.unwrap();
    HapticHelper.light();
    showSuccessNotification(AppLocalizations.of(context).eventDuplicated);
    Navigator.pushReplacementNamed(context, '/event', arguments: copy.id);
  }

  Future<void> _deleteEvent(Event event) async {
    final colors = BrainColors.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.card,
        title: Text(AppLocalizations.of(context).deleteEventTitle),
        content: Text(
          AppLocalizations.of(context).deleteConfirmTitle(event.title),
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
      final eventsProv = context.read<EventsProvider>();
      final deleted = await eventsProv.deleteEvent(event.id);
      if (!deleted || !mounted) return;
      showSuccessNotification(
        AppLocalizations.of(context).eventDeleted,
        actionLabel: AppLocalizations.of(context).undo,
        onAction: () {
          unawaited(eventsProv.restoreEvent(event.id));
        },
      );
      Navigator.pop(context);
      HapticHelper.medium();
    }
  }

  @override
  Widget build(BuildContext context) {
    final event = _isEditing
        ? context.select<EventsProvider, Event?>(
            (p) => p.getEventById(widget.eventId!),
          )
        : null;
    if (_isEditing && event == null && !_showForm) {
      // Lookups are synchronous: once loaded, null means the event is gone,
      // not that it is still arriving.
      final eventsProv = context.read<EventsProvider>();
      if (!eventsProv.isLoaded) {
        if (eventsProv.loadFailed) {
          return LoadErrorScreen(onRetry: () => eventsProv.loadEvents());
        }
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return Scaffold(
        backgroundColor: BrainColors.of(context).scaffoldBackground,
        appBar: AppBar(
          leading: const BackButton(),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: const SafeArea(child: EntityGoneView()),
      );
    }
    if (_showForm || !_isEditing) {
      return _buildFormView(event);
    }
    return _buildDetailView(event!);
  }

  Widget _buildDetailView(Event event) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final dateFormat = DateFormat('EEEE, d MMM yyyy', locale);
    final shortDateFormat = DateFormat('d MMM yyyy', locale);
    final timeFormat = DateFormat(FormatPrefs.timePattern);
    final typeConfig = context
        .watch<EventTypeConfigsProvider>()
        .getConfigForEventType(event.eventType);
    final configColor = typeConfig.color;
    final iconColor = colors.readableText(configColor);
    final startLabel = event.allDay
        ? l10n.allDay
        : timeFormat.format(event.startDate);
    final end = event.endDate;
    final duration =
        !event.allDay && end != null && end.isAfter(event.startDate)
            ? end.difference(event.startDate)
            : null;
    final durationText = duration == null
        ? ''
        : duration.inMinutes >= 60
        ? ' (${duration.inHours} h)'
        : ' (${duration.inMinutes} min)';

    return Scaffold(
      backgroundColor: colors.scaffoldBackground,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.alphaBlend(
                      configColor.withValues(alpha: 0.24),
                      colors.scaffoldBackground,
                    ),
                    Color.alphaBlend(
                      configColor.withValues(alpha: 0.08),
                      colors.scaffoldBackground,
                    ),
                    colors.scaffoldBackground,
                  ],
                  stops: const [0.0, 0.7, 1.0],
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          icon: Icon(
                            Icons.arrow_back_rounded,
                            color: colors.textPrimary,
                          ),
                          tooltip: MaterialLocalizations.of(
                            context,
                          ).backButtonTooltip,
                          onPressed: () => Navigator.pop(context),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: Icon(
                            event.isFavorite
                                ? Icons.favorite_rounded
                                : Icons.favorite_outline_rounded,
                            color: event.isFavorite
                                ? colors.red
                                : colors.textPrimary,
                          ),
                          tooltip: event.isFavorite
                              ? l10n.favorite
                              : l10n.addToFavorites,
                          onPressed: () => context
                              .read<EventsProvider>()
                              .toggleFavorite(event.id),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.edit_outlined,
                            color: colors.textPrimary,
                          ),
                          tooltip: l10n.edit,
                          onPressed: () => setState(() => _showForm = true),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.copy_rounded,
                            color: colors.textPrimary,
                          ),
                          tooltip: l10n.duplicate,
                          onPressed: () => _duplicateEvent(event),
                        ),
                        IconButton(
                          icon: Icon(Icons.delete_outline, color: colors.red),
                          tooltip: l10n.delete,
                          onPressed: () => _deleteEvent(event),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: configColor.withValues(alpha: 0.14),
                              border: Border.all(color: configColor, width: 2),
                            ),
                            child: Center(
                              child: Icon(
                                typeConfig.resolvedIcon,
                                size: 30,
                                color: iconColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildDetailChip(
                                  label: eventTypeDisplayName(l10n, typeConfig),
                                  color: configColor,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  event.title,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                    color: colors.textPrimary,
                                    height: 1.2,
                                  ),
                                ),
                              ],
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
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildInfoCard(
                    children: [
                      _buildInfoRow(
                        icon: Icons.schedule_rounded,
                        label: _capitalize(dateFormat.format(event.startDate)),
                        subtitle: event.allDay
                            ? startLabel
                            : '$startLabel – ${timeFormat.format(end ?? event.startDate)}$durationText',
                        color: configColor,
                        trailing: _isEventInProgress(event)
                            ? _buildDetailChip(
                                label: l10n.tripStatusInProgress,
                                color: const Color(0xFFF59E0B),
                              )
                            : null,
                      ),
                      if (end != null && end != event.startDate) ...[
                        const SizedBox(height: 14),
                        Divider(
                          height: 1,
                          color: colors.border.withValues(alpha: 0.6),
                        ),
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.only(left: 48),
                          child: Text(
                            '${l10n.endsLabel}: ${shortDateFormat.format(end)}${event.allDay ? '' : ' ${timeFormat.format(end)}'}',
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (event.recurrence != null) ...[
                    const SizedBox(height: 14),
                    _buildInfoCard(
                      children: [
                        _buildInfoRow(
                          icon: Icons.repeat_rounded,
                          label: l10n.repetitionLabel,
                          subtitle: _recurrenceLabel(event.recurrence!),
                          color: configColor,
                          trailing: _buildDetailChip(
                            label: _recurrenceSummary(event.recurrence!),
                            color: configColor,
                          ),
                        ),
                        if (event.reminderMinutesBefore != null) ...[
                          const SizedBox(height: 12),
                          Padding(
                            padding: const EdgeInsets.only(left: 48),
                            child: Text(
                              '${l10n.reminderLabel}: ${_formatReminder(event.reminderMinutesBefore!)}',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                  if (event.location.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _buildInfoCard(
                      children: [
                        _buildInfoRow(
                          icon: Icons.location_on_outlined,
                          label: l10n.locationLabel,
                          subtitle: event.location,
                          color: configColor,
                        ),
                        if (event.latitude != null &&
                            event.longitude != null) ...[
                          const SizedBox(height: 12),
                          GestureDetector(
                            onTap: () => _openInMaps(event),
                            child: Container(
                              width: double.infinity,
                              height: 132,
                              decoration: BoxDecoration(
                                color: Color.alphaBlend(
                                  configColor.withValues(alpha: 0.08),
                                  colors.surface,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: colors.border.withValues(alpha: 0.7),
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.location_on_rounded,
                                    size: 34,
                                    color: configColor,
                                  ),
                                  const SizedBox(height: 10),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.card,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: configColor.withValues(
                                          alpha: 0.4,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.map_outlined,
                                          size: 16,
                                          color: configColor,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          l10n.tripOpenInMaps,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: colors.readableText(
                                              configColor,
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
                        ],
                      ],
                    ),
                  ],
                  if (event.url.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _buildInfoCard(
                      onTap: () => _openEventUrl(event.url),
                      children: [
                        _buildInfoRow(
                          icon: Icons.link_rounded,
                          label: l10n.linkLabel,
                          subtitle: event.url,
                          color: configColor,
                          trailing: Icon(
                            Icons.open_in_new_rounded,
                            size: 16,
                            color: configColor,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (event.recurrence == null &&
                      event.reminderMinutesBefore != null) ...[
                    const SizedBox(height: 14),
                    _buildInfoCard(
                      children: [
                        _buildInfoRow(
                          icon: Icons.notifications_none_rounded,
                          label: l10n.reminderLabel,
                          subtitle: _formatReminder(
                            event.reminderMinutesBefore!,
                          ),
                          color: configColor,
                        ),
                      ],
                    ),
                  ],
                  if (event.description.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _buildInfoCard(
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.notes_outlined,
                              size: 18,
                              color: configColor,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '${l10n.notes} / ${l10n.description}',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          event.description,
                          style: TextStyle(
                            fontSize: 14,
                            color: colors.textSecondary,
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _capitalize(String value) =>
      value.isEmpty ? value : value[0].toUpperCase() + value.substring(1);

  bool _isEventInProgress(Event event) {
    final now = DateTime.now();
    final start = event.startDate;
    final end = event.endDate ?? start.add(const Duration(hours: 1));
    return !now.isBefore(start) && !now.isAfter(end);
  }

  String _recurrenceSummary(RecurrenceRule rule) {
    final l10n = AppLocalizations.of(context);
    return switch (rule.frequency) {
      RecurrenceFrequency.daily => l10n.everyDay,
      RecurrenceFrequency.weekly => l10n.everyWeek,
      RecurrenceFrequency.monthly => l10n.everyMonth,
      RecurrenceFrequency.yearly => l10n.everyYear,
    };
  }

  Widget _buildDetailChip({required String label, required Color color}) {
    final colors = BrainColors.of(context);
    final background = Color.alphaBlend(
      color.withValues(alpha: 0.16),
      colors.scaffoldBackground,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: BrainColors.readableOn(background),
        ),
      ),
    );
  }

  String _formatReminder(int minutes) {
    final l10n = AppLocalizations.of(context);
    if (minutes < 0) return l10n.noReminder;
    if (minutes == 0) return l10n.reminderAtTime;
    if (minutes < 60) return l10n.reminderMinutesBefore(minutes);
    if (minutes < 1440) {
      final hours = minutes ~/ 60;
      return hours == 1
          ? l10n.reminderOneHour
          : l10n.reminderHoursBefore(hours);
    }
    final days = minutes ~/ 1440;
    return days == 1 ? l10n.reminderOneDay : l10n.reminderDaysBefore(days);
  }

  Widget _buildInfoCard({required List<Widget> children, VoidCallback? onTap}) {
    final colors = BrainColors.of(context);
    final card = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border.withValues(alpha: 0.85)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: card,
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String subtitle,
    required Color color,
    Widget? trailing,
  }) {
    final colors = BrainColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 18, color: colors.readableText(color)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 13,
                  color: colors.textSecondary,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing],
      ],
    );
  }

  String _recurrenceLabel(RecurrenceRule rule) {
    final l10n = AppLocalizations.of(context);
    final freqLabels = {
      RecurrenceFrequency.daily: l10n.recurrenceDaily,
      RecurrenceFrequency.weekly: l10n.recurrenceWeekly,
      RecurrenceFrequency.monthly: l10n.recurrenceMonthly,
      RecurrenceFrequency.yearly: l10n.recurrenceYearly,
    };
    final freq = freqLabels[rule.frequency] ?? '';
    final label = rule.interval > 1
        ? l10n.everyInterval(rule.interval, freq)
        : freq;
    if (rule.count != null) return '$label (${l10n.timesCount(rule.count!)})';
    if (rule.endDate != null) {
      final date = DateFormat.yMMMd(l10n.localeName).format(rule.endDate!);
      return '$label ${l10n.untilDate(date)}';
    }
    return label;
  }

  Widget _buildFormView(Event? event) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (!shouldPop) return;
        if (!mounted) return;
        Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: colors.scaffoldBackground,
        appBar: AppBar(
          backgroundColor: colors.scaffoldBackground,
          elevation: 0,
          title: Text(
            _isEditing ? l10n.editEvent : l10n.newEvent,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
          actions: [
            if (_isEditing)
              IconButton(
                icon: Icon(Icons.delete_outline, color: colors.red),
                tooltip: l10n.delete,
                onPressed: () => event != null ? _deleteEvent(event) : null,
              ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton(
                onPressed: _save,
                child: Text(
                  l10n.save,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colors.accentText,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: KeyboardAwarePadding(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 48),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _FormCard(
                    child: Column(
                      children: [
                        KeyedSubtree(
                          key: _titleFieldKey,
                          child: TextField(
                            selectAllOnFocus: false,
                            controller: _titleController,
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              color: colors.textPrimary,
                              height: 1.3,
                            ),
                            decoration: validationErrorDecoration(
                              context,
                              InputDecoration(
                                hintText: l10n.eventTitleHint,
                                hintStyle: TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700,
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
                              _titleError,
                            ),
                            onChanged: (_) {
                              if (_titleError != null) {
                                setState(() => _titleError = null);
                              }
                            },
                            autofocus: !_isEditing,
                            textInputAction: TextInputAction.next,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Stack(
                          children: [
                            TextField(
                              selectAllOnFocus: false,
                              controller: _descController,
                              style: TextStyle(
                                fontSize: 15,
                                color: colors.textSecondary,
                                height: 1.5,
                              ),
                              decoration: InputDecoration(
                                hintText: l10n.eventDescriptionHint,
                                hintStyle: TextStyle(
                                  fontSize: 15,
                                  color: colors.textTertiary,
                                ),
                                filled: true,
                                fillColor: colors.surface,
                                contentPadding: const EdgeInsets.fromLTRB(
                                  14,
                                  14,
                                  40,
                                  36,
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
                              maxLines: null,
                              minLines: 3,
                              textInputAction: TextInputAction.next,
                            ),
                            Positioned(
                              right: 12,
                              bottom: 10,
                              child: IgnorePointer(
                                child: Icon(
                                  Icons.notes_outlined,
                                  size: 16,
                                  color: colors.textTertiary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _FormSection(
                    title: l10n.eventTypeLabel,
                    icon: Icons.category_outlined,
                    children: [
                      _buildEventTypeSelector(),
                      const SizedBox(height: 10),
                      Semantics(
                        button: true,
                        child: GestureDetector(
                          onTap: () => EventTypeManager.show(context),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: colors.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.tune_rounded,
                                  size: 15,
                                  color: colors.textTertiary,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    l10n.manageTypes,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 15,
                                  color: colors.textTertiary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _FormSection(
                    title: l10n.dateAndTime,
                    icon: Icons.schedule_outlined,
                    children: [
                      _buildAllDayToggle(),
                      Divider(
                        height: 1,
                        color: colors.border.withValues(alpha: 0.6),
                      ),
                      KeyedSubtree(
                        key: _dateFieldKey,
                        child: _buildDateFields(),
                      ),
                      Divider(
                        height: 1,
                        color: colors.border.withValues(alpha: 0.6),
                      ),
                      _buildSettingRow(
                        icon: Icons.repeat_outlined,
                        label: l10n.repetitionLabel,
                        value: _formRecurrenceSummary(),
                      ),
                      const SizedBox(height: 12),
                      KeyedSubtree(
                        key: _recurrenceFieldKey,
                        child: _buildRecurrenceSelector(),
                      ),
                      const SizedBox(height: 14),
                      Divider(
                        height: 1,
                        color: colors.border.withValues(alpha: 0.6),
                      ),
                      _buildReminderRow(),
                      const SizedBox(height: 14),
                      Divider(
                        height: 1,
                        color: colors.border.withValues(alpha: 0.6),
                      ),
                      _buildLocationRow(),
                      const SizedBox(height: 14),
                      Divider(
                        height: 1,
                        color: colors.border.withValues(alpha: 0.6),
                      ),
                      TextField(
                        selectAllOnFocus: false,
                        controller: _urlController,
                        style: TextStyle(
                          fontSize: 14,
                          color: colors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: l10n.addLinkHint,
                          hintStyle: TextStyle(
                            fontSize: 14,
                            color: colors.textTertiary,
                          ),
                          prefixIcon: Icon(
                            Icons.link_rounded,
                            size: 18,
                            color: colors.textTertiary,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
                        ),
                        keyboardType: TextInputType.url,
                        textInputAction: TextInputAction.next,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSettingRow({
    required IconData icon,
    required String label,
    String? value,
    Widget? child,
    VoidCallback? onTap,
  }) {
    final colors = BrainColors.of(context);
    final row = Row(
      children: [
        Icon(icon, size: 18, color: colors.textTertiary),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 10),
        if (child != null)
          Expanded(child: child)
        else
          Expanded(
            child: Text(
              value ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
          ),
        if (onTap != null) ...[
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_right_rounded,
            size: 16,
            color: colors.textTertiary,
          ),
        ],
      ],
    );
    if (onTap == null) return row;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: row,
      ),
    );
  }

  Widget _buildLocationRow() {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return GestureDetector(
      onTap: () async {
        final result = await MapLocationPicker.show(
          context,
          initial: _locationController.text,
          lat: _latitude,
          lng: _longitude,
        );
        if (result != null && result.displayName.isNotEmpty) {
          setState(() {
            _locationController.text = result.displayName;
            _latitude = result.latitude;
            _longitude = result.longitude;
          });
        }
      },
      child: Row(
        children: [
          Icon(
            Icons.location_on_outlined,
            size: 18,
            color: colors.textTertiary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _locationController.text.isNotEmpty
                  ? _locationController.text
                  : l10n.searchLocationHint,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _locationController.text.isNotEmpty
                    ? colors.textPrimary
                    : colors.textTertiary,
              ),
            ),
          ),
          if (_locationController.text.isNotEmpty)
            Semantics(
              button: true,
              label: l10n.clear,
              child: GestureDetector(
                onTap: () => setState(() {
                  _locationController.text = '';
                  _latitude = null;
                  _longitude = null;
                }),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Icon(
                    Icons.close,
                    size: 16,
                    color: colors.textTertiary,
                  ),
                ),
              ),
            ),
          Icon(
            Icons.chevron_right_rounded,
            size: 16,
            color: colors.textTertiary,
          ),
        ],
      ),
    );
  }

  String _formRecurrenceSummary() {
    final l10n = AppLocalizations.of(context);
    return switch (_recurrenceFrequency) {
      null => l10n.noRepeat,
      RecurrenceFrequency.daily => l10n.everyDay,
      RecurrenceFrequency.weekly => l10n.everyWeek,
      RecurrenceFrequency.monthly => l10n.everyMonth,
      RecurrenceFrequency.yearly => l10n.everyYear,
    };
  }

  Widget _buildEventTypeSelector() {
    final colors = BrainColors.of(context);
    final configsProv = context.watch<EventTypeConfigsProvider>();
    final availableTypes = configsProv.availableEventTypes;
    if (availableTypes.isEmpty) return const SizedBox.shrink();
    if (!availableTypes.contains(_eventType)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _eventType = availableTypes.first);
      });
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: availableTypes.map((type) {
        final config = configsProv.getConfigForEventType(type);
        final displayLabel = eventTypeDisplayName(
          AppLocalizations.of(context),
          config,
        );
        final isSelected = type == _eventType;
        return Semantics(
          button: true,
          selected: isSelected,
          child: GestureDetector(
            onTap: () => setState(() => _eventType = type),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: isSelected
                    ? colors.accent.withValues(alpha: 0.16)
                    : colors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isSelected
                      ? colors.accent.withValues(alpha: 0.55)
                      : colors.border,
                  width: isSelected ? 1.4 : 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    config.resolvedIcon,
                    size: 16,
                    color: isSelected
                        ? colors.accentText
                        : colors.textSecondary,
                  ),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      displayLabel,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isSelected
                            ? colors.textPrimary
                            : colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildAllDayToggle() {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(Icons.wb_sunny_outlined, size: 18, color: colors.textTertiary),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              AppLocalizations.of(context).allDay,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
          ),
          Switch(
            value: _allDay,
            onChanged: (v) => setState(() {
              _allDay = v;
              _dateError = null;
            }),
            activeTrackColor: colors.accent.withValues(alpha: 0.4),
            activeThumbColor: colors.accent,
          ),
        ],
      ),
    );
  }

  Widget _buildDateFields() {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        _buildDateRow(
          label: l10n.startTime,
          date: _startDate,
          time: _allDay ? null : _startTime,
          hasError: _dateError != null,
          onDatePicked: (d) => setState(() {
            _startDate = d;
            _dateError = null;
          }),
          onTimePicked: (t) => setState(() {
            _startTime = t;
            _dateError = null;
          }),
        ),
        Divider(height: 1, color: colors.border.withValues(alpha: 0.6)),
        _buildDateRow(
          label: l10n.endTime,
          date: _endDate,
          time: _allDay ? null : _endTime,
          hasError: _dateError != null,
          onDatePicked: (d) => setState(() {
            _endDate = d;
            _dateError = null;
            if (!_allDay && _endTime == null) {
              _endTime = _defaultEndTime();
            }
          }),
          onTimePicked: (t) => setState(() {
            _endTime = t;
            _dateError = null;
          }),
          showClear: _endDate != null,
          onClear: () => setState(() {
            _endDate = null;
            _endTime = null;
            _dateError = null;
          }),
        ),
        if (_dateError != null) ...[
          const SizedBox(height: 6),
          fieldErrorText(context, _dateError)!,
        ],
      ],
    );
  }

  Widget _buildDateRow({
    required String label,
    required DateTime? date,
    required TimeOfDay? time,
    required ValueChanged<DateTime> onDatePicked,
    ValueChanged<TimeOfDay>? onTimePicked,
    bool showClear = false,
    VoidCallback? onClear,
    bool hasError = false,
  }) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final dateText = date == null
        ? l10n.noDueDate
        : _capitalize(DateFormat('EEEE, d MMM yyyy', locale).format(date));
    final valueColor = hasError
        ? BrainColors.validationError
        : colors.textPrimary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      button: true,
                      child: GestureDetector(
                        onTap: () async {
                          final picked = await _pickDate(date);
                          if (picked != null) onDatePicked(picked);
                        },
                        child: Text(
                          dateText,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: valueColor,
                          ),
                        ),
                      ),
                    ),
                    if (time != null && onTimePicked != null) ...[
                      Text(
                        ' — ',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: colors.textTertiary,
                        ),
                      ),
                      Semantics(
                        button: true,
                        child: GestureDetector(
                          onTap: () async {
                            final picked = await showAppTimePicker(
                              context: context,
                              initialTime: time,
                            );
                            if (picked != null) onTimePicked(picked);
                          },
                          child: Text(
                            time.format(context),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: valueColor,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: colors.textTertiary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            width: 28,
            child: showClear && onClear != null
                ? Semantics(
                    button: true,
                    label: l10n.clear,
                    child: GestureDetector(
                      onTap: onClear,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Icon(
                          Icons.close,
                          size: 16,
                          color: colors.textTertiary,
                        ),
                      ),
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }

  Future<DateTime?> _pickDate(DateTime? current) {
    final anchor = current ?? DateTime.now();
    final first = DateTime(1900);
    final last = DateTime(2100);
    final initial = anchor.isBefore(first)
        ? first
        : (anchor.isAfter(last) ? last : anchor);
    return showAppDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
  }

  Widget _buildDateField({
    required String label,
    required DateTime? date,
    required TimeOfDay? time,
    required ValueChanged<DateTime> onDatePicked,
    ValueChanged<TimeOfDay>? onTimePicked,
    bool showClear = false,
    VoidCallback? onClear,
    bool hasError = false,
  }) {
    final colors = BrainColors.of(context);
    final timeValue = time;
    final onTimePickedValue = onTimePicked;
    final hasTime = timeValue != null && onTimePickedValue != null;
    final borderColor = hasError ? BrainColors.validationError : colors.border;

    // Label above the controls and flexible widths: on a 320 dp phone with
    // large text the old 40 px label column plus a fixed time chip pushed the
    // date row into a 6 px overflow.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty) ...[
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.textTertiary,
            ),
          ),
          const SizedBox(height: 6),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: hasTime ? 3 : 1,
              child: Semantics(
                button: true,
                child: GestureDetector(
                  onTap: () async {
                    final picked = await _pickDate(date);
                    if (picked != null) onDatePicked(picked);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.calendar_today,
                          size: 16,
                          color: colors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            date != null
                                ? DateFormat.yMd(
                                    AppLocalizations.of(context).localeName,
                                  ).format(date)
                                : AppLocalizations.of(context).noDueDate,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                        if (showClear) ...[
                          const SizedBox(width: 4),
                          Semantics(
                            button: true,
                            label: AppLocalizations.of(context).clear,
                            child: GestureDetector(
                              onTap: onClear,
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Icon(
                                  Icons.close,
                                  size: 16,
                                  color: colors.textTertiary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (hasTime) ...[
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Semantics(
                  button: true,
                  child: GestureDetector(
                    onTap: () async {
                      final picked = await showAppTimePicker(
                        context: context,
                        initialTime: timeValue,
                      );
                      if (picked != null) onTimePickedValue(picked);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.access_time,
                            size: 16,
                            color: colors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              timeValue.format(context),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  /// Label for a reminder outside the preset list below. Only reachable
  /// through imported data; the presets keep their hand-picked labels.
  String _reminderLabelFor(int minutes, AppLocalizations l10n) {
    if (minutes < 0) return l10n.noReminder;
    if (minutes < 60) return l10n.reminderMinutesBefore(minutes);
    final hours = minutes ~/ 60;
    if (hours == 1) return l10n.reminderOneHour;
    return l10n.reminderHoursBefore(hours);
  }

  Widget _buildReminderRow() {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    const presets = [null, kEventNoReminder, 0, 5, 10, 15, 30, 60, 120, 1440];
    final stored = _reminderMinutesBefore;
    final options = <int?>[
      ...presets,
      if (stored != null && !presets.contains(stored)) stored,
    ];
    final labels = <int?, String>{
      null: l10n.defaultReminder,
      kEventNoReminder: l10n.noReminder,
      0: l10n.reminderAtTime,
      5: l10n.reminderMinutesBefore(5),
      10: l10n.reminderMinutesBefore(10),
      15: l10n.reminderMinutesBefore(15),
      30: l10n.reminderMinutesBefore(30),
      60: l10n.reminderOneHour,
      120: l10n.reminderHoursBefore(2),
      1440: l10n.reminderOneDay,
      if (stored != null && !presets.contains(stored))
        stored: _reminderLabelFor(stored, l10n),
    };
    return _buildSettingRow(
      icon: Icons.notifications_none_rounded,
      label: l10n.reminderLabel,
      value: labels[stored] ?? '',
      onTap: () async {
        final picked = await showModalBottomSheet<int>(
          context: context,
          backgroundColor: colors.card,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          builder: (ctx) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (var i = 0; i < options.length; i++)
                  ListTile(
                    title: Text(
                      labels[options[i]]!,
                      style: TextStyle(fontSize: 14, color: colors.textPrimary),
                    ),
                    selected: options[i] == stored,
                    onTap: () => Navigator.pop(ctx, i),
                  ),
              ],
            ),
          ),
        );
        if (picked != null) {
          setState(() => _reminderMinutesBefore = options[picked]);
        }
      },
    );
  }

  Widget _buildRecurrenceSelector() {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final freqChips = <_FreqChip>[
      _FreqChip(null, l10n.noRepeat),
      _FreqChip(RecurrenceFrequency.daily, l10n.everyDay),
      _FreqChip(RecurrenceFrequency.weekly, l10n.everyWeek),
      _FreqChip(RecurrenceFrequency.monthly, l10n.everyMonth),
      _FreqChip(RecurrenceFrequency.yearly, l10n.everyYear),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: freqChips.map((chip) {
            final isSelected = chip.freq == _recurrenceFrequency;
            return Semantics(
              button: true,
              inMutuallyExclusiveGroup: true,
              selected: isSelected,
              child: GestureDetector(
                onTap: () => setState(() {
                  _recurrenceFrequency = chip.freq;
                  _recurrenceError = null;
                  if (chip.freq == null) _recurrenceEndCondition = 0;
                }),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? colors.textPrimary.withValues(alpha: 0.12)
                        : colors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? colors.textPrimary.withValues(alpha: 0.5)
                          : colors.border,
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Text(
                    chip.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected
                          ? colors.textPrimary
                          : colors.textSecondary,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        if (_recurrenceFrequency != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _recurrenceError != null
                    ? BrainColors.validationError
                    : colors.border,
                width: _recurrenceError != null ? 1.6 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _recurrenceIntervalRow(),
                const SizedBox(height: 14),
                Divider(height: 1, color: colors.border),
                const SizedBox(height: 14),
                _recurrenceEndRow(),
                if (_recurrenceError != null) ...[
                  const SizedBox(height: 8),
                  fieldErrorText(context, _recurrenceError)!,
                ],
                if (_recurrenceEndCondition == 1) ...[
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.only(left: 32),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 64,
                          child: TextField(
                            selectAllOnFocus: false,
                            textInputAction: TextInputAction.next,
                            controller: _recurrenceCountController,
                            keyboardType: TextInputType.number,
                            onChanged: (_) {
                              if (_recurrenceError != null) {
                                setState(() => _recurrenceError = null);
                              }
                            },
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: _inputDecoration(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppLocalizations.of(context).occurrences,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_recurrenceEndCondition == 2) ...[
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.only(left: 32),
                    child: _buildDateField(
                      label: '',
                      date: _recurrenceEndDate,
                      time: null,
                      onDatePicked: (d) => setState(() {
                        _recurrenceEndDate = d;
                        _recurrenceError = null;
                      }),
                      showClear: _recurrenceEndDate != null,
                      onClear: () => setState(() => _recurrenceEndDate = null),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _recurrenceIntervalRow() {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final detailStyle = TextStyle(
      fontSize: 12,
      color: colors.accentText,
      fontWeight: FontWeight.w500,
    );
    // Wrap instead of Row: the weekday/day/month suffix made this line wider
    // than a 320 dp phone (and any larger text scale) once a recurrence was on.
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        Icon(Icons.repeat, size: 18, color: colors.textTertiary),
        Text(l10n.everyLabel, style: const TextStyle(fontSize: 14)),
        SizedBox(
          width: 56,
          child: TextField(
            selectAllOnFocus: false,
            textInputAction: TextInputAction.done,
            controller: _recurrenceIntervalController,
            keyboardType: TextInputType.number,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
            decoration: _inputDecoration(),
          ),
        ),
        Text(_intervalUnitLabel(), style: const TextStyle(fontSize: 14)),
        if (_recurrenceFrequency == RecurrenceFrequency.weekly)
          Text(
            l10n.onWeekday(_weekdayLabel(_startDate.weekday)),
            style: detailStyle,
          ),
        if (_recurrenceFrequency == RecurrenceFrequency.monthly)
          Text(l10n.onDayOfMonth(_startDate.day), style: detailStyle),
        if (_recurrenceFrequency == RecurrenceFrequency.yearly)
          Text(
            l10n.onMonthDay(
              DateFormat.MMMMd(l10n.localeName).format(_startDate),
            ),
            style: detailStyle,
          ),
      ],
    );
  }

  Widget _recurrenceEndRow() {
    final colors = BrainColors.of(context);
    return Row(
      children: [
        Icon(Icons.stop_circle_outlined, size: 18, color: colors.textTertiary),
        const SizedBox(width: 10),
        Text(
          AppLocalizations.of(context).endsLabel,
          style: const TextStyle(fontSize: 14),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colors.border),
            ),
            child: DropdownButton<int>(
              value: _recurrenceEndCondition,
              dropdownColor: colors.card,
              underline: const SizedBox.shrink(),
              isExpanded: true,
              items: [
                DropdownMenuItem(
                  value: 0,
                  child: Text(AppLocalizations.of(context).neverLabel),
                ),
                DropdownMenuItem(
                  value: 1,
                  child: Text(AppLocalizations.of(context).afterLabel),
                ),
                DropdownMenuItem(
                  value: 2,
                  child: Text(AppLocalizations.of(context).onLabel),
                ),
              ],
              onChanged: (value) => setState(() {
                _recurrenceEndCondition = value ?? 0;
                _recurrenceError = null;
              }),
            ),
          ),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration() {
    final colors = BrainColors.of(context);
    return InputDecoration(
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: colors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: colors.border),
      ),
      filled: true,
      fillColor: colors.card,
    );
  }

  String _intervalUnitLabel() {
    final l10n = AppLocalizations.of(context);
    switch (_recurrenceFrequency) {
      case RecurrenceFrequency.daily:
        return l10n.unitDays;
      case RecurrenceFrequency.weekly:
        return l10n.unitWeeks;
      case RecurrenceFrequency.monthly:
        return l10n.unitMonths;
      case RecurrenceFrequency.yearly:
        return l10n.unitYears;
      default:
        return '';
    }
  }

  String _weekdayLabel(int weekday) {
    final locale = AppLocalizations.of(context).localeName;
    // 2024-01-01 was a Monday, so it works as the reference week.
    final reference = DateTime(2024, 1, 1).add(Duration(days: weekday - 1));
    return DateFormat.EEEE(locale).format(reference);
  }
}

int? _readNullableInt(String text) {
  if (text.trim().isEmpty) return null;
  return int.tryParse(text.trim());
}

class _FreqChip {
  final RecurrenceFrequency? freq;
  final String label;
  const _FreqChip(this.freq, this.label);
}

class _FormCard extends StatelessWidget {
  final Widget child;
  const _FormCard({required this.child});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: child,
    );
  }
}

class _FormSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;
  const _FormSection({
    required this.title,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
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
          Row(
            children: [
              Icon(icon, size: 16, color: colors.textTertiary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.textTertiary,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}
