// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// Date picker with the same action labels used by every other dialog.
///
/// The Material defaults come from `MaterialLocalizations`, whose Spanish
/// labels are uppercase ("CANCELAR" / "ACEPTAR"). Custom dialogs use the ARB
/// labels ("Cancelar" / "Aceptar"), so the picker looked inconsistent.
Future<DateTime?> showAppDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  DateTime? currentDate,
  DatePickerEntryMode initialEntryMode = DatePickerEntryMode.calendar,
  DatePickerMode initialDatePickerMode = DatePickerMode.day,
  String? helpText,
  String? errorFormatText,
  String? errorInvalidText,
  String? fieldLabelText,
  String? fieldHintText,
  SelectableDayPredicate? selectableDayPredicate,
  Widget Function(BuildContext, Widget?)? builder,
}) {
  final l10n = AppLocalizations.of(context);
  final safeInitialDate = initialDate.isBefore(firstDate)
      ? firstDate
      : (initialDate.isAfter(lastDate) ? lastDate : initialDate);
  return showDatePicker(
    context: context,
    initialDate: safeInitialDate,
    firstDate: firstDate,
    lastDate: lastDate,
    currentDate: currentDate,
    initialEntryMode: initialEntryMode,
    initialDatePickerMode: initialDatePickerMode,
    helpText: helpText,
    cancelText: l10n.cancel,
    confirmText: l10n.accept,
    errorFormatText: errorFormatText,
    errorInvalidText: errorInvalidText,
    fieldLabelText: fieldLabelText,
    fieldHintText: fieldHintText,
    selectableDayPredicate: selectableDayPredicate,
    builder: builder,
  );
}

/// Combined date + time picker. Picks a date first, then a time, and merges
/// them into a single [DateTime] (preserving the chosen day with the chosen
/// hour/minute). Returns null when either step is cancelled.
Future<DateTime?> showAppDateTimePicker({
  required BuildContext context,
  required DateTime initialDate,
  DateTime? firstDate,
  DateTime? lastDate,
  DatePickerEntryMode initialEntryMode = DatePickerEntryMode.calendar,
  TimePickerEntryMode timeEntryMode = TimePickerEntryMode.dial,
  Widget Function(BuildContext, Widget?)? builder,
}) async {
  final date = await showAppDatePicker(
    context: context,
    initialDate: initialDate,
    firstDate: firstDate ?? DateTime(2000),
    lastDate: lastDate ?? DateTime(2100),
    initialEntryMode: initialEntryMode,
    builder: builder,
  );
  if (date == null) return null;
  if (!context.mounted) return null;
  final time = await showAppTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initialDate),
    initialEntryMode: timeEntryMode,
    builder: builder,
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

Future<TimeOfDay?> showAppTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
  TimePickerEntryMode initialEntryMode = TimePickerEntryMode.dial,
  String? helpText,
  String? errorInvalidText,
  String? hourLabelText,
  String? minuteLabelText,
  Widget Function(BuildContext, Widget?)? builder,
}) {
  final l10n = AppLocalizations.of(context);
  return showTimePicker(
    context: context,
    initialTime: initialTime,
    initialEntryMode: initialEntryMode,
    helpText: helpText,
    cancelText: l10n.cancel,
    confirmText: l10n.accept,
    errorInvalidText: errorInvalidText,
    hourLabelText: hourLabelText,
    minuteLabelText: minuteLabelText,
    builder: builder,
  );
}
