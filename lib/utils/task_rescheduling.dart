// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/task.dart';
import 'app_pickers.dart';

final _firstRescheduleDate = DateTime(1900, 1, 1);
final _lastRescheduleDate = DateTime(2100, 12, 31);

Future<DateTime?> pickTaskRescheduleDate(
  BuildContext context,
  Task task,
) async {
  final now = DateTime.now();
  final originalDueDate = task.dueDate;
  final initial = _dateOnly(originalDueDate ?? now);
  final initialDate = initial.isBefore(_firstRescheduleDate)
      ? _firstRescheduleDate
      : initial.isAfter(_lastRescheduleDate)
          ? _lastRescheduleDate
          : initial;

  final selected = await showAppDatePicker(
    context: context,
    initialDate: initialDate,
    firstDate: _firstRescheduleDate,
    lastDate: _lastRescheduleDate,
    helpText: AppLocalizations.of(context).rescheduleTask,
  );
  if (selected == null) return null;
  return dateWithOriginalDueTime(selected, originalDueDate);
}

/// Uses the picked calendar day while preserving a task's existing due time.
/// Tasks without a due time remain date-only at local midnight.
DateTime dateWithOriginalDueTime(DateTime date, DateTime? originalDueDate) =>
    DateTime(
      date.year,
      date.month,
      date.day,
      originalDueDate?.hour ?? 0,
      originalDueDate?.minute ?? 0,
      originalDueDate?.second ?? 0,
      originalDueDate?.millisecond ?? 0,
      originalDueDate?.microsecond ?? 0,
    );

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);
