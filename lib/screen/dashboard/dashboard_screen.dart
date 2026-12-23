// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/routes.dart';
import '../../models/dashboard_data.dart';
import '../../models/note.dart';
import '../../providers/books_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/daily_planner_provider.dart';
import '../../providers/diary_provider.dart';
import '../../providers/events_provider.dart';
import '../../providers/finance_provider.dart';
import '../../providers/goals_provider.dart';
import '../../providers/gym_provider.dart';
import '../../providers/media_provider.dart';
import '../../providers/medications_provider.dart';
import '../../providers/notes_provider.dart';
import '../../providers/projects_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/trips_provider.dart';

import '../../utils/calendar_day.dart';
import '../../utils/responsive_helper.dart';
import '../../widgets/skeleton_card.dart';
import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../config/design/tokens.dart';

import 'dashboard_header_widget.dart';
import 'dashboard_calendar_widget.dart';
import 'dashboard_stats_widget.dart';
import 'dashboard_overdue_widget.dart';
import 'dashboard_widgets.dart';
import 'dashboard_module_overview.dart';
import '../../widgets/load_error_screen.dart';
import '../../widgets/permission_status_banner.dart';
import '../../widgets/section_tip_banner.dart';

class DashboardScreen extends StatefulWidget {
  /// Lets the overview tiles jump to their module. HomeScreen owns the tab
  /// index, so the dashboard only reports the destination id.
  final ValueChanged<String>? onOpenTab;

  const DashboardScreen({super.key, this.onOpenTab});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  DateTime _selectedDate = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    // The agenda starts on today: read that day so the timeline is not empty.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(context.read<DailyPlannerProvider>().planFor(_selectedDate));
      }
    });
  }

  List<DateTime> get _weekDays {
    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);
    return List.generate(7, (i) => addCalendarDays(startOfDay, i - 3));
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dashboardData = context.select<DashboardProvider, DashboardData>(
      (p) => p.data,
    );
    final tasksLoaded = context.select<TasksProvider, bool>((p) => p.isLoaded);
    final projectsLoaded = context.select<ProjectsProvider, bool>(
      (p) => p.isLoaded,
    );
    final notesLoaded = context.select<NotesProvider, bool>((p) => p.isLoaded);
    final goalsLoaded = context.select<GoalsProvider, bool>((p) => p.isLoaded);
    final planner = context.watch<DailyPlannerProvider>();
    final intention = planner.intention;
    final recentNotes = context.select<NotesProvider, List<Note>>(
      (p) => p.recentNotes.take(3).toList(),
    );
    final vis = context.select<SettingsProvider, Map<String, bool>>(
      (p) => p.dashboardSectionVisibility,
    );
    final sectionOrder = context.select<SettingsProvider, List<String>>(
      (p) => p.dashboardSectionOrder,
    );

    final tasksFailed = context.select<TasksProvider, bool>(
      (p) => p.loadFailed,
    );
    final projectsFailed = context.select<ProjectsProvider, bool>(
      (p) => p.loadFailed,
    );
    final notesFailed = context.select<NotesProvider, bool>(
      (p) => p.loadFailed,
    );
    final goalsFailed = context.select<GoalsProvider, bool>(
      (p) => p.loadFailed,
    );
    if (tasksFailed || projectsFailed || notesFailed || goalsFailed) {
      return LoadErrorView(
        onRetry: () {
          context.read<TasksProvider>().loadTasks();
          context.read<ProjectsProvider>().loadProjects();
          context.read<NotesProvider>().loadNotes();
          context.read<GoalsProvider>().loadGoals();
        },
      );
    }
    if (!tasksLoaded || !projectsLoaded || !notesLoaded || !goalsLoaded) {
      return _buildSkeleton();
    }

    final overdue = dashboardData.overdueTasks.take(2).toList();

    final sectionWidgets = <String, List<Widget>>{};
    if (vis['moduleOverview'] == true) {
      sectionWidgets['moduleOverview'] = [
        const SizedBox(height: 22),
        DashboardModuleOverview(onOpenTab: widget.onOpenTab),
      ];
    }
    if (vis['calendar'] == true) {
      sectionWidgets['calendar'] = [
        const SizedBox(height: 20),
        CalendarWeekRibbon(
          selectedDate: _selectedDate,
          weekDays: _weekDays,
          onDateSelected: (date) {
            setState(() => _selectedDate = date);
            // The agenda of another day is read on its own: the shared plan
            // keeps pointing at today, so Today and the review never show
            // the day picked here.
            unawaited(planner.planFor(date));
          },
        ),
      ];
    }
    if (vis['timeline'] == true) {
      sectionWidgets['timeline'] = [
        const SizedBox(height: 16),
        TimelineAgenda(
          selectedDate: _selectedDate,
          plan: planner.cachedPlanFor(_selectedDate) ?? const DailyPlan(),
          tasksProv: context.read<TasksProvider>(),
          onToggleBlockCompleted: (taskId) =>
              planner.toggleTimeBlockCompleted(taskId, date: _selectedDate),
          onToggleTask: (taskId) =>
              planner.toggleTaskInDay(taskId, date: _selectedDate),
        ),
      ];
    }
    if (vis['stats'] == true) {
      sectionWidgets['stats'] = [
        const SizedBox(height: 24),
        DashboardStatsGrid(data: dashboardData),
      ];
    }
    if (vis['sparkline'] == true && dashboardData.last7Counts.isNotEmpty) {
      sectionWidgets['sparkline'] = [
        const SizedBox(height: 20),
        ProductivitySparkline(dailyCounts: dashboardData.last7Counts),
      ];
    }
    if (vis['heatmap'] == true && dashboardData.last28Counts.isNotEmpty) {
      sectionWidgets['heatmap'] = [
        const SizedBox(height: 16),
        WeeklyHeatmap(dailyCounts: dashboardData.last28Counts),
      ];
    }
    if (vis['chartDonut'] == true) {
      sectionWidgets['chartDonut'] = [
        const SizedBox(height: 20),
        _TaskStatusDonut(),
      ];
    }
    if (vis['chartBar'] == true && dashboardData.last7Counts.isNotEmpty) {
      sectionWidgets['chartBar'] = [
        const SizedBox(height: 20),
        _WeeklyBarChart(dailyCounts: dashboardData.last7Counts),
      ];
    }
    if (vis['overdue'] == true && overdue.isNotEmpty) {
      sectionWidgets['overdue'] = [
        const SizedBox(height: 20),
        OverdueSection(overdueTasks: overdue),
      ];
    }
    if (vis['recentNotes'] == true && recentNotes.isNotEmpty) {
      sectionWidgets['recentNotes'] = [
        const SizedBox(height: 24),
        _RecentNotesSection(notes: recentNotes),
      ];
    }

    final orderedSectionWidgets = <Widget>[];
    for (final section in sectionOrder) {
      final widgets = sectionWidgets[section];
      if (widgets == null) continue;
      orderedSectionWidgets.addAll(widgets);
    }

    return RefreshIndicator(
      onRefresh: () async {
        // The overview shows every module, so a pull must refresh every list
        // it summarises instead of leaving stale counts behind.
        await Future.wait([
          context.read<TasksProvider>().loadTasks(),
          context.read<ProjectsProvider>().loadProjects(),
          context.read<NotesProvider>().loadNotes(),
          context.read<GoalsProvider>().loadGoals(),
          context.read<BooksProvider>().loadItems(),
          context.read<DiaryProvider>().loadEntries(),
          context.read<EventsProvider>().loadEvents(),
          context.read<FinanceProvider>().loadTransactions(),
          context.read<GymProvider>().loadEntries(),
          context.read<MediaProvider>().loadItems(),
          context.read<MedicationsProvider>().loadItems(),
          context.read<TripsProvider>().loadTrips(),
        ]);
      },
      displacement: 80,
      edgeOffset: 20,
      child: SingleChildScrollView(
        controller: _scrollController,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Padding(
              padding: ResponsiveHelper.getResponsivePadding(context).copyWith(
                bottom:
                    ResponsiveHelper.getResponsivePadding(context).bottom + 100,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const PermissionStatusBanner(
                    padding: EdgeInsets.fromLTRB(0, 0, 0, 4),
                  ),
                  const SectionTipBanner(
                    screenId: 'dashboard',
                    padding: EdgeInsets.fromLTRB(0, 6, 0, 18),
                  ),
                  DashboardHeader(
                    todayProgress: dashboardData.todayProgress,
                    completedUpcomingTasks:
                        dashboardData.completedUpcomingTasks,
                    totalUpcomingTasks: dashboardData.totalUpcomingTasks,
                    intention: intention,
                    onIntentionChanged: (v) =>
                        context.read<DailyPlannerProvider>().setIntention(v),
                  ),
                  const SizedBox(height: 12),
                  const _WeeklyReviewCard(),
                  ...orderedSectionWidgets,
                  const SizedBox(height: 120),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSkeleton() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        children: [
          const SkeletonCard(height: 160),
          const SizedBox(height: 16),
          const SkeletonCard(height: 80),
          const SizedBox(height: 16),
          const SkeletonGrid(itemCount: 4, baseCellHeight: 196),
        ],
      ),
    );
  }
}

class _RecentNotesSection extends StatelessWidget {
  final List<Note> notes;

  const _RecentNotesSection({required this.notes});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12),
          child: Row(
            children: [
              Icon(
                Icons.history_rounded,
                size: 16,
                color: colors.textSecondary,
              ),
              const SizedBox(width: 8),
              Text(
                AppLocalizations.of(context).recentNotes.toUpperCase(),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: colors.textTertiary,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
        ),
        ...notes.map((note) => _RecentNoteTile(note: note)),
      ],
    );
  }
}

class _RecentNoteTile extends StatelessWidget {
  final Note note;
  const _RecentNoteTile({required this.note});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: colors.card.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: () =>
              Navigator.pushNamed(context, '/note', arguments: note.id),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: colors.cyan.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.sticky_note_2_outlined,
                    size: 14,
                    color: colors.cyan,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        note.title.isNotEmpty
                            ? note.title
                            : AppLocalizations.of(context).untitled,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      if (note.notebook.isNotEmpty)
                        Text(
                          note.notebook,
                          style: TextStyle(
                            fontSize: 10,
                            color: colors.textTertiary,
                          ),
                        ),
                    ],
                  ),
                ),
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
    );
  }
}

// ─── TASK STATUS DONUT ─────────────────────────────────────────────

class _TaskStatusDonut extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final tasks = context.watch<TasksProvider>();
    final total = tasks.tasks.length;
    if (total == 0) return const SizedBox.shrink();

    final sections = <_DonutData>[
      _DonutData(
        AppLocalizations.of(context).pendingTasks,
        tasks.todoTasks.length.toDouble(),
        colors.blue,
      ),
      _DonutData(
        AppLocalizations.of(context).statusInProgress,
        tasks.inProgressTasks.length.toDouble(),
        colors.orange,
      ),
      _DonutData(
        AppLocalizations.of(context).completedTasks,
        tasks.doneTasks.length.toDouble(),
        colors.green,
      ),
      _DonutData(
        AppLocalizations.of(context).cancelledTasks,
        tasks.cancelledTasks.length.toDouble(),
        colors.textTertiary,
      ),
    ]..removeWhere((s) => s.count <= 0);

    final totalDouble = sections.fold(0.0, (sum, s) => sum + s.count);
    String percentOf(double value) =>
        totalDouble <= 0 ? '0%' : '${(value / totalDouble * 100).round()}%';
    final summary =
        '${AppLocalizations.of(context).statusDistribution}. '
        '${sections.map((section) => '${section.label} '
            '${section.count.toInt()} (${percentOf(section.count)})').join(', ')}';

    return Container(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(BrainRadius.xl),
        border: Border.all(color: colors.border),
      ),
      padding: const EdgeInsets.all(BrainSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context).statusDistribution,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: BrainSpacing.xl),
          Center(
            child: Semantics(
              label: summary,
              child: SizedBox(
                height: 160,
                width: 160,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        sections: sections
                            .map(
                              (d) => PieChartSectionData(
                                value: d.count,
                                color: d.color,
                                radius: 42,
                                showTitle: false,
                                borderSide: BorderSide(
                                  color: colors.card,
                                  width: 2,
                                ),
                              ),
                            )
                            .toList(),
                        centerSpaceRadius: 56,
                        sectionsSpace: 1,
                      ),
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          totalDouble.toInt().toString(),
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: colors.textPrimary,
                            letterSpacing: -0.5,
                          ),
                        ),
                        Text(
                          AppLocalizations.of(context).total,
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.textTertiary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: BrainSpacing.lg),
          ...sections.map(
            (d) => Padding(
              padding: const EdgeInsets.only(bottom: BrainSpacing.sm),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: d.color,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: BrainSpacing.sm),
                  Expanded(
                    child: Text(
                      d.label,
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: d.color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${d.count.toInt()} · ${percentOf(d.count)}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: d.color,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DonutData {
  final String label;
  final double count;
  final Color color;
  const _DonutData(this.label, this.count, this.color);
}

// ─── WEEKLY BAR CHART ──────────────────────────────────────────────

class _WeeklyBarChart extends StatelessWidget {
  final List<int> dailyCounts;
  const _WeeklyBarChart({required this.dailyCounts});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final maxVal = dailyCounts.reduce((a, b) => a > b ? a : b);
    final locale = AppLocalizations.of(context).localeName;
    final dayLabels = [
      for (var i = 0; i < dailyCounts.length; i++)
        DateFormat.E(locale).format(
          DateTime.now().subtract(Duration(days: dailyCounts.length - 1 - i)),
        ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: colors.card.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.hairline),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bar_chart_rounded, size: 16, color: colors.blue),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  AppLocalizations.of(context).completedTasks,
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
                  AppLocalizations.of(
                    context,
                  ).totalCount(dailyCounts.reduce((a, b) => a + b)),
                  style: TextStyle(fontSize: 10, color: colors.textTertiary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Semantics(
            label:
                '${AppLocalizations.of(context).completedTasks}: '
                '${dailyCounts.fold<int>(0, (sum, value) => sum + value)}',
            child: SizedBox(
              height: 120,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(dailyCounts.length, (i) {
                  final count = dailyCounts[i];
                  final height = maxVal == 0 ? 0.0 : (count / maxVal) * 80;
                  final day = dayLabels[i];
                  final isToday = i == dailyCounts.length - 1;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (count > 0)
                            Text(
                              '$count',
                              style: TextStyle(
                                fontSize: 8,
                                fontWeight: FontWeight.w600,
                                color: colors.textSecondary,
                              ),
                            ),
                          const SizedBox(height: 2),
                          Container(
                            height: height.clamp(0, 80),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [
                                  colors.blue.withValues(
                                    alpha: isToday ? 0.75 : 0.6,
                                  ),
                                  colors.blue.withValues(
                                    alpha: isToday ? 1 : 0.8,
                                  ),
                                ],
                              ),
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                              boxShadow: isToday
                                  ? [
                                      BoxShadow(
                                        color: colors.blue.withValues(
                                          alpha: 0.25,
                                        ),
                                        blurRadius: 6,
                                      ),
                                    ]
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            day,
                            style: TextStyle(
                              fontSize: 9,
                              color: colors.textTertiary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyReviewCard extends StatelessWidget {
  const _WeeklyReviewCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Material(
      color: colors.card,
      borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
        onTap: () => Navigator.pushNamed(context, AppRoutes.weeklyReview),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
            border: Border.all(color: colors.accent.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.event_repeat_rounded,
                  size: 20,
                  color: colors.accentText,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.weeklyReviewTitle,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.weeklyReviewSubtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.3,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: colors.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
