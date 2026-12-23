// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/task.dart';
import '../../models/time_block.dart';
import '../../providers/daily_planner_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../utils/format_prefs.dart';
import '../../widgets/task_card.dart';

// ─── TIMELINE AGENDA ─────────────────────────────────────────────────

class TimelineAgenda extends StatelessWidget {
  final DateTime selectedDate;
  final DailyPlan plan;
  final TasksProvider tasksProv;
  final void Function(String taskId) onToggleBlockCompleted;
  final void Function(String taskId) onToggleTask;

  const TimelineAgenda({
    super.key,
    required this.selectedDate,
    required this.plan,
    required this.tasksProv,
    required this.onToggleBlockCompleted,
    required this.onToggleTask,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final allTasks = tasksProv.tasks;
    final taskById = {for (final task in allTasks) task.id: task};
    // A task moved to the trash removes its slot from the agenda: the stored
    // block is not rendered as an empty or "deleted task" row.
    final blocks =
        plan.timeBlocks
            .where((block) => taskById.containsKey(block.taskId))
            .toList()
          ..sort((a, b) {
            final aMin = a.startHour * 60 + a.startMinute;
            final bMin = b.startHour * 60 + b.startMinute;
            return aMin.compareTo(bMin);
          });
    final isToday = _isSameDay(selectedDate, DateTime.now());

    final dateString = isToday
        ? l10n.today
        : '${_dayAbbr(context, selectedDate)} ${selectedDate.day}';

    final blockedTaskIds = blocks.map((b) => b.taskId).toSet();
    final plannedIds = plan.plannedTaskIds;
    final unscheduledIds = plannedIds.difference(blockedTaskIds);
    final unscheduledTasks = unscheduledIds
        .map((id) => allTasks.where((t) => t.id == id).firstOrNull)
        .whereType<Task>()
        .toList();

    final tasksDueToday = allTasks
        .where(
          (t) =>
              t.dueDate != null &&
              _isSameDay(t.dueDate!, selectedDate) &&
              t.isActive &&
              !blockedTaskIds.contains(t.id) &&
              !plannedIds.contains(t.id),
        )
        .toList();

    final completedBlocks = blocks.where((b) => b.isCompleted).length;
    final totalBlocks = blocks.length;
    final hasContent =
        blocks.isNotEmpty ||
        unscheduledTasks.isNotEmpty ||
        tasksDueToday.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.schedule_rounded, color: colors.blue, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.agendaForDate(dateString),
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
            if (totalBlocks > 0) ...[
              const SizedBox(width: 8),
              Text(
                '$completedBlocks/$totalBlocks',
                style: TextStyle(
                  fontSize: 12,
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (!hasContent)
          _emptyAgenda(context)
        else ...[
          if (blocks.isNotEmpty) ...[
            _buildTimeline(context, blocks, taskById, l10n),
            const SizedBox(height: 16),
          ],
          if (unscheduledTasks.isNotEmpty) ...[
            _buildUnscheduledSection(context, unscheduledTasks, l10n),
            const SizedBox(height: 16),
          ],
          if (tasksDueToday.isNotEmpty) ...[
            _buildTasksDueSection(context, tasksDueToday, l10n),
          ],
        ],
      ],
    );
  }

  Widget _emptyAgenda(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        color: colors.card.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.hairline, width: 1),
      ),
      child: Column(
        children: [
          Icon(
            Icons.event_busy_rounded,
            size: 32,
            color: colors.textTertiary.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 8),
          Text(
            AppLocalizations.of(context).clearDay,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            AppLocalizations.of(context).noTasksForDate,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: colors.textTertiary),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              ElevatedButton.icon(
                onPressed: () => Navigator.pushNamed(context, '/task'),
                icon: const Icon(Icons.add, size: 14),
                label: Text(l10n.createTask),
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.blue.withValues(alpha: 0.15),
                  foregroundColor: colors.textPrimary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTimeline(
    BuildContext context,
    List<TimeBlock> blocks,
    Map<String, Task> taskById,
    AppLocalizations l10n,
  ) {
    final colors = BrainColors.of(context);
    const startHour = 6;
    const endHour = 23;
    final hourCount = endHour - startHour;

    return Container(
      decoration: BoxDecoration(
        color: colors.card.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.hairline, width: 1),
      ),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      child: SizedBox(
        height: hourCount * 60.0 + 20,
        child: Stack(
          children: [
            for (int h = startHour; h <= endHour; h++)
              Positioned(
                top: (h - startHour) * 60.0,
                left: 0,
                right: 0,
                height: 1,
                child: Container(
                  margin: const EdgeInsets.only(left: 52, right: 8),
                  decoration: BoxDecoration(
                    color: colors.textPrimary.withValues(
                      alpha: h == DateTime.now().hour ? 0.08 : 0.03,
                    ),
                    border: h == DateTime.now().hour
                        ? Border(
                            top: BorderSide(
                              color: colors.accent.withValues(alpha: 0.3),
                              width: 1,
                            ),
                          )
                        : null,
                  ),
                ),
              ),
            for (int h = startHour; h <= endHour; h++)
              Positioned(
                top: (h - startHour) * 60.0 - 6,
                left: 8,
                child: SizedBox(
                  width: 36,
                  child: Text(
                    FormatPrefs.formatTime(DateTime(2000, 1, 1, h)),
                    style: TextStyle(
                      fontSize: 9,
                      color: colors.textTertiary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            for (final block in blocks)
              _buildBlockBanner(
                context,
                block,
                taskById[block.taskId]!,
                startHour,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBlockBanner(
    BuildContext context,
    TimeBlock block,
    Task task,
    int startHour,
  ) {
    final colors = BrainColors.of(context);
    final top = (block.startHour - startHour) * 60.0 + block.startMinute;
    final height = block.durationMinutes.toDouble();

    return Positioned(
      top: top,
      left: 52,
      right: 8,
      height: height.clamp(28, 200),
      child: GestureDetector(
        onTap: () => Navigator.pushNamed(context, '/task', arguments: task.id),
        child: Container(
          decoration: BoxDecoration(
            color:
                (block.isCompleted ? colors.green : _colorForTask(task, colors))
                    .withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color:
                  (block.isCompleted
                          ? colors.green
                          : _colorForTask(task, colors))
                      .withValues(alpha: 0.25),
              width: 1,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              Semantics(
                button: true,
                label: AppLocalizations.of(context).markAsDone,
                child: GestureDetector(
                  onTap: () => onToggleBlockCompleted(block.taskId),
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: block.isCompleted
                          ? colors.green
                          : Colors.transparent,
                      border: Border.all(
                        color: block.isCompleted
                            ? colors.green
                            : colors.textTertiary,
                        width: 1.5,
                      ),
                    ),
                    child: block.isCompleted
                        ? Icon(Icons.check, size: 10, color: colors.onAccent)
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: block.isCompleted
                            ? colors.textTertiary
                            : colors.textPrimary,
                        decoration: block.isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    Text(
                      '${block.startLabel} - ${block.endLabel}',
                      style: TextStyle(
                        fontSize: 9,
                        color: colors.textTertiary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _priorityColor(task.priority, colors),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _colorForTask(Task task, BrainColors colors) {
    if (task.isOverdue) return colors.red;
    switch (task.priority) {
      case TaskPriority.urgent:
        return colors.red;
      case TaskPriority.high:
        return colors.orange;
      case TaskPriority.medium:
        return colors.blue;
      case TaskPriority.low:
        return colors.textTertiary;
    }
  }

  Color _priorityColor(TaskPriority p, BrainColors colors) {
    switch (p) {
      case TaskPriority.low:
        return colors.textTertiary;
      case TaskPriority.medium:
        return colors.blue;
      case TaskPriority.high:
        return colors.orange;
      case TaskPriority.urgent:
        return colors.red;
    }
  }

  Widget _buildUnscheduledSection(
    BuildContext context,
    List<Task> tasks,
    AppLocalizations l10n,
  ) {
    final colors = BrainColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.inbox_rounded, size: 14, color: colors.textTertiary),
            const SizedBox(width: 6),
            Text(
              l10n.unscheduled,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: colors.textTertiary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${tasks.length}',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: colors.textSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Column(
          children: tasks.map((task) {
            return TaskCard(
              task: task,
              compact: true,
              onTap: () =>
                  Navigator.pushNamed(context, '/task', arguments: task.id),
              onToggle: () => onToggleTask(task.id),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildTasksDueSection(
    BuildContext context,
    List<Task> tasks,
    AppLocalizations l10n,
  ) {
    final colors = BrainColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.event_note_rounded, size: 14, color: colors.blue),
            const SizedBox(width: 6),
            Text(
              l10n.dueThisDay,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: colors.blue.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${tasks.length}',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Column(
          children: tasks.map((task) {
            return TaskCard(
              task: task,
              compact: true,
              onTap: () =>
                  Navigator.pushNamed(context, '/task', arguments: task.id),
            );
          }).toList(),
        ),
      ],
    );
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _dayAbbr(BuildContext context, DateTime date) {
    final label = DateFormat.E(
      AppLocalizations.of(context).localeName,
    ).format(date);
    return label.isEmpty ? label : label[0].toUpperCase() + label.substring(1);
  }
}

// ─── PRODUCTIVITY SPARKLINE ──────────────────────────────────────────

class ProductivitySparkline extends StatelessWidget {
  final List<int> dailyCounts;

  const ProductivitySparkline({super.key, required this.dailyCounts});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final maxVal = dailyCounts.reduce((a, b) => a > b ? a : b).toDouble();
    final spots = <FlSpot>[];
    for (int i = 0; i < dailyCounts.length; i++) {
      spots.add(FlSpot(i.toDouble(), dailyCounts[i].toDouble()));
    }

    return Container(
      decoration: BoxDecoration(
        color: colors.card.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.hairline, width: 1),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.trending_up_rounded, size: 16, color: colors.green),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  l10n.productivityTrend,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  '${l10n.last7Days} · ${AppLocalizations.of(context).completedCount(dailyCounts.reduce((a, b) => a + b))}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10, color: colors.textTertiary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Semantics(
            label:
                '${l10n.productivityTrend}: '
                '${dailyCounts.fold<int>(0, (sum, value) => sum + value)}',
            child: SizedBox(
              height: 80,
              child: spots.length < 2
                  ? Center(
                      child: Text(
                        l10n.noData,
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textTertiary,
                        ),
                      ),
                    )
                  : LineChart(
                      LineChartData(
                        minY: 0,
                        maxY: maxVal < 1 ? 2 : maxVal * 1.3,
                        gridData: FlGridData(
                          show: true,
                          horizontalInterval: maxVal < 2 ? 1 : null,
                          getDrawingHorizontalLine: (value) =>
                              FlLine(color: colors.hairline, strokeWidth: 1),
                          drawVerticalLine: false,
                        ),
                        titlesData: FlTitlesData(
                          leftTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 20,
                              interval: 1,
                              getTitlesWidget: (value, meta) {
                                final idx = value.toInt();
                                if (idx < 0 || idx >= dailyCounts.length) {
                                  return const SizedBox.shrink();
                                }
                                final day = DateFormat.E(l10n.localeName)
                                    .format(
                                      DateTime.now().subtract(
                                        Duration(
                                          days: dailyCounts.length - 1 - idx,
                                        ),
                                      ),
                                    );
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    day,
                                    style: TextStyle(
                                      fontSize: 9,
                                      color: colors.textTertiary,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        lineTouchData: LineTouchData(
                          touchTooltipData: LineTouchTooltipData(
                            tooltipRoundedRadius: 8,
                            tooltipPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            fitInsideHorizontally: true,
                            fitInsideVertically: true,
                            tooltipBorder: BorderSide(color: colors.hairline),
                            getTooltipColor: (_) => colors.cardElevated,
                            getTooltipItems: (spots) {
                              return spots.map((spot) {
                                final index = spot.x.toInt();
                                final day = DateFormat.MMMEd(l10n.localeName)
                                    .format(
                                      DateTime.now().subtract(
                                        Duration(
                                          days: dailyCounts.length - 1 - index,
                                        ),
                                      ),
                                    );
                                return LineTooltipItem(
                                  '$day\n${spot.y.toInt()}',
                                  TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                );
                              }).toList();
                            },
                          ),
                        ),
                        lineBarsData: [
                          LineChartBarData(
                            spots: spots,
                            isCurved: true,
                            preventCurveOverShooting: true,
                            color: colors.green,
                            barWidth: 2.5,
                            isStrokeCapRound: true,
                            dotData: FlDotData(
                              show: true,
                              getDotPainter: (spot, percent, barData, index) {
                                return FlDotCirclePainter(
                                  radius: 2.5,
                                  color: colors.green,
                                  strokeWidth: 0,
                                );
                              },
                            ),
                            belowBarData: BarAreaData(
                              show: true,
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  colors.green.withValues(alpha: 0.22),
                                  colors.green.withValues(alpha: 0),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── WEEKLY HEATMAP ─────────────────────────────────────────────────

class WeeklyHeatmap extends StatelessWidget {
  final List<int> dailyCounts;

  const WeeklyHeatmap({super.key, required this.dailyCounts});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final maxVal = dailyCounts.isEmpty
        ? 1
        : dailyCounts.reduce((a, b) => a > b ? a : b);
    final weeks = <List<int>>[];
    for (int w = 0; w < 4; w++) {
      final week = <int>[];
      for (int d = 0; d < 7; d++) {
        final idx = w * 7 + d;
        week.add(idx < dailyCounts.length ? dailyCounts[idx] : 0);
      }
      weeks.add(week);
    }

    return Container(
      decoration: BoxDecoration(
        color: colors.card.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.hairline, width: 1),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.grid_view_rounded, size: 16, color: colors.accent),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  l10n.heatmap,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              const Spacer(),
              if (dailyCounts.isNotEmpty)
                Flexible(
                  child: Text(
                    AppLocalizations.of(
                      context,
                    ).completedCount(dailyCounts.reduce((a, b) => a + b)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10, color: colors.textTertiary),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Column(
            children: weeks.asMap().entries.map((entry) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: entry.value.asMap().entries.map((cell) {
                    final count = cell.value;
                    final intensity = maxVal == 0 ? 0.0 : count / maxVal;
                    return Container(
                      width: 24,
                      height: 24,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: count == 0
                            ? colors.surface
                            : colors.green.withValues(
                                alpha: 0.15 + intensity * 0.6,
                              ),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: count == 0
                              ? colors.hairline
                              : colors.green.withValues(
                                  alpha: 0.2 + intensity * 0.4,
                                ),
                          width: 0.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        count == 0 ? '' : '$count',
                        style: TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w600,
                          color: count > 0
                              ? colors.onAccent.withValues(alpha: 0.7)
                              : Colors.transparent,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
