// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/task.dart';
import '../../providers/tasks_provider.dart';

class CalendarWeekRibbon extends StatelessWidget {
  final DateTime selectedDate;
  final List<DateTime> weekDays;
  final ValueChanged<DateTime> onDateSelected;

  const CalendarWeekRibbon({
    super.key,
    required this.selectedDate,
    required this.weekDays,
    required this.onDateSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final tasks = context.select<TasksProvider, List<Task>>((p) => p.tasks);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.date_range_rounded, color: colors.accent, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                AppLocalizations.of(context).weeklyCalendar,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: colors.textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Seven equal chips always fit the available width. A horizontal list
        // with scrolling disabled clipped the last day on narrow phones.
        SizedBox(
          height: 72,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < weekDays.length; index++) ...[
                if (index > 0) const SizedBox(width: 6),
                Expanded(
                  child: _WeekDayChip(
                    day: weekDays[index],
                    isSelected: _isSameDay(weekDays[index], selectedDate),
                    isToday: _isSameDay(weekDays[index], DateTime.now()),
                    hasTasks: tasks.any(
                      (t) =>
                          t.isActive &&
                          t.dueDate != null &&
                          _isSameDay(t.dueDate!, weekDays[index]),
                    ),
                    onTap: () => onDateSelected(weekDays[index]),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _WeekDayChip extends StatelessWidget {
  const _WeekDayChip({
    required this.day,
    required this.isSelected,
    required this.isToday,
    required this.hasTasks,
    required this.onTap,
  });

  final DateTime day;
  final bool isSelected;
  final bool isToday;
  final bool hasTasks;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            gradient: isSelected
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [colors.accent, const Color(0xFF6D28D9)],
                  )
                : null,
            color: isSelected ? null : colors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? Colors.transparent
                  : isToday
                  ? colors.accent.withValues(alpha: 0.4)
                  : colors.hairline,
              width: isToday ? 1.5 : 1,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: colors.accent.withValues(alpha: 0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _dayNameAbbr(context, day),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected
                        ? colors.onAccent.withValues(alpha: 0.9)
                        : colors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${day.day}',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: isSelected
                        ? colors.onAccent
                        : isToday
                        ? colors.accent
                        : colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: hasTasks
                      ? (isSelected ? colors.onAccent : colors.accent)
                      : Colors.transparent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _dayNameAbbr(BuildContext context, DateTime date) {
    // Short weekday names come from the active locale; `weekday` is 1..7 with
    // Sunday last while the symbols list starts on Sunday.
    final symbols = DateFormat.E(
      AppLocalizations.of(context).localeName,
    ).dateSymbols;
    final label = symbols.SHORTWEEKDAYS[date.weekday % 7];
    if (label.isEmpty) return '';
    return label[0].toUpperCase() + label.substring(1);
  }
}
