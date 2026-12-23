// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../config/routes.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/books_provider.dart';
import '../../providers/finance_provider.dart';
import '../../providers/goals_provider.dart';
import '../../providers/media_provider.dart';
import '../../providers/game_provider.dart';
import '../../providers/notes_provider.dart';
import '../../providers/projects_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../providers/trips_provider.dart';
import '../../utils/calendar_day.dart';
import '../../utils/format_prefs.dart';
import '../../widgets/charts/chart_scale.dart';

/// Statistics hub: one overview of the whole second brain and a direct entry
/// to each module's own charts. Detailed numbers stay in the module screens;
/// this page only keeps what is comparable across modules.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_loadMissing());
    });
  }

  /// Modules that are not visited yet have not read their storage. Load them
  /// once so this page can show real counts without waiting for a tab switch.
  Future<void> _loadMissing() async {
    final futures = <Future<void>>[];
    final finance = context.read<FinanceProvider>();
    if (!finance.isLoaded) futures.add(finance.loadTransactions());
    final media = context.read<MediaProvider>();
    if (!media.isLoaded) futures.add(media.loadItems());
    final games = context.read<GameProvider>();
    if (!games.isLoaded) futures.add(games.loadItems());
    final books = context.read<BooksProvider>();
    if (!books.isLoaded) futures.add(books.loadItems());
    final trips = context.read<TripsProvider>();
    if (!trips.isLoaded) futures.add(trips.loadTrips());
    if (futures.isNotEmpty) await Future.wait(futures);
  }

  Future<void> _refresh() async {
    await Future.wait([
      context.read<TasksProvider>().loadTasks(),
      context.read<ProjectsProvider>().loadProjects(),
      context.read<GoalsProvider>().loadGoals(),
      context.read<NotesProvider>().loadNotes(),
      context.read<FinanceProvider>().loadTransactions(),
      context.read<MediaProvider>().loadItems(),
      context.read<GameProvider>().loadItems(),
      context.read<BooksProvider>().loadItems(),
      context.read<TripsProvider>().loadTrips(),
    ]);
  }

  List<DateTime> _last7Days() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return List.generate(7, (index) => addCalendarDays(today, index - 6));
  }

  /// Percentage change in tasks completed during the last 7 days compared to
  /// the previous 7 days. No prior activity counts as a full positive trend.
  int _weeklyTrendDelta(TasksProvider tasks) {
    final days = _last7Days();
    final weekStart = days.first;
    final weekEnd = addCalendarDays(days.last, 1);
    final previousStart = addCalendarDays(weekStart, -7);
    int completedBetween(DateTime start, DateTime end) =>
        tasks.tasks.where((task) {
          final completedAt = task.completedAt;
          return completedAt != null &&
              !completedAt.isBefore(start) &&
              completedAt.isBefore(end);
        }).length;
    final current = completedBetween(weekStart, weekEnd);
    final previous = completedBetween(previousStart, weekStart);
    if (previous == 0) return current == 0 ? 0 : 100;
    return (((current - previous) / previous) * 100).round();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final tasks = context.watch<TasksProvider>();
    final projects = context.watch<ProjectsProvider>();
    final goals = context.watch<GoalsProvider>();
    final notes = context.watch<NotesProvider>();
    final finance = context.watch<FinanceProvider>();
    final media = context.watch<MediaProvider>();
    final games = context.watch<GameProvider>();
    final books = context.watch<BooksProvider>();
    final trips = context.watch<TripsProvider>();
    final symbol = context.select<SettingsProvider, String>(
      (settings) => settings.currencySymbol,
    );
    final averageGoalProgress = goals.goals.isEmpty
        ? 0.0
        : goals.goals.fold<double>(0, (sum, goal) => sum + goal.progress) /
              goals.goals.length;

    return Scaffold(
      backgroundColor: colors.scaffoldBackground,
      appBar: AppBar(
        backgroundColor: colors.scaffoldBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        titleSpacing: 0,
        title: Text(
          l10n.statistics,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: colors.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              _buildHero(context, tasks),
              const SizedBox(height: 14),
              _buildWeeklyActivity(context, tasks),
              const SizedBox(height: 20),
              Text(
                l10n.statsModules,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 700 ? 4 : 2;
                  const gap = 12.0;
                  final width =
                      (constraints.maxWidth - gap * (columns - 1)) / columns;
                  final modules = <_ModuleEntry>[
                    _ModuleEntry(
                      title: l10n.tasks,
                      value: '${(tasks.completionRate * 100).round()}%',
                      subtitle: '${tasks.doneTasks.length}/${tasks.totalTasks}',
                      icon: Icons.checklist_rounded,
                      color: colors.blue,
                      tintColor: colors.accent,
                      route: AppRoutes.statsTasks,
                    ),
                    _ModuleEntry(
                      title: l10n.financeTitle,
                      value: finance.isLoaded
                          ? FormatPrefs.formatMoneyWhole(
                              finance.allTimeBalance,
                              symbol: symbol,
                            )
                          : '—',
                      subtitle: l10n.financeBalance,
                      icon: Icons.account_balance_wallet_rounded,
                      color: colors.green,
                      route: AppRoutes.statsFinance,
                    ),
                    _ModuleEntry(
                      title: l10n.navMedia,
                      value: media.isLoaded
                          ? '${media.watchingItems.length}'
                          : '—',
                      subtitle: l10n.mediaStatusWatching,
                      icon: Icons.movie_outlined,
                      color: colors.purple,
                      route: AppRoutes.statsMedia,
                    ),
                    _ModuleEntry(
                      title: l10n.navGames,
                      value: games.isLoaded
                          ? '${games.playingItems.length}'
                          : '—',
                      subtitle: l10n.gameStatusPlaying,
                      icon: Icons.sports_esports_rounded,
                      color: colors.cyan,
                      route: AppRoutes.statsGames,
                    ),
                    _ModuleEntry(
                      title: l10n.navBooks,
                      value: books.isLoaded
                          ? '${books.readingItems.length}'
                          : '—',
                      subtitle: l10n.bookStatusReading,
                      icon: Icons.menu_book_rounded,
                      color: colors.orange,
                      route: AppRoutes.statsBooks,
                    ),
                    _ModuleEntry(
                      title: l10n.trips,
                      value: trips.isLoaded
                          ? '${trips.upcomingTrips.length}'
                          : '—',
                      subtitle: l10n.tripUpcoming,
                      icon: Icons.flight_takeoff_rounded,
                      color: colors.cyan,
                      route: AppRoutes.statsTrips,
                    ),
                    _ModuleEntry(
                      title: l10n.goals,
                      value: '${(averageGoalProgress * 100).round()}%',
                      subtitle: l10n.average,
                      icon: Icons.track_changes_rounded,
                      color: colors.accent,
                      route: AppRoutes.statsGoals,
                    ),
                    _ModuleEntry(
                      title: l10n.projects,
                      value: '${projects.activeProjects.length}',
                      subtitle: l10n.active,
                      icon: Icons.folder_open_outlined,
                      color: colors.orange,
                      route: AppRoutes.statsProjects,
                    ),
                    _ModuleEntry(
                      title: l10n.notes,
                      value: '${notes.notes.length}',
                      subtitle: l10n.notebooksCount(notes.notebooks.length),
                      icon: Icons.sticky_note_2_outlined,
                      color: colors.cyan,
                      route: AppRoutes.statsNotes,
                    ),
                  ];
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final module in modules)
                        SizedBox(
                          width: width,
                          child: _ModuleCard(module: module),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHero(BuildContext context, TasksProvider tasks) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final isLight = Theme.of(context).brightness == Brightness.light;
    final completion = tasks.completionRate.clamp(0.0, 1.0);
    final delta = _weeklyTrendDelta(tasks);
    final percentStart = isLight
        ? colors.accentText
        : Color.lerp(colors.accent, Colors.white, 0.55)!;
    final percentEnd = isLight
        ? colors.blue
        : Color.lerp(colors.cyan, Colors.white, 0.3)!;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(colors.card, colors.accent, 0.22)!,
            Color.lerp(colors.card, colors.blue, 0.10)!,
          ],
        ),
        borderRadius: BorderRadius.circular(BrainRadius.scale(20)),
        border: Border.all(color: colors.accent.withValues(alpha: 0.32)),
        boxShadow: [
          BoxShadow(
            color: colors.accent.withValues(alpha: 0.10),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights_rounded, size: 16, color: colors.accentText),
              const SizedBox(width: 6),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    l10n.productivityTrend,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (bounds) => LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [percentStart, percentEnd],
                ).createShader(bounds),
                child: Text(
                  '${(completion * 100).round()}%',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.0,
                    height: 1.0,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _TrendPill(delta: delta),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final fillWidth = constraints.maxWidth * completion;
                return Stack(
                  children: [
                    Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: colors.surface.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    Container(
                      height: 6,
                      width: fillWidth,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [colors.accent, colors.blue, colors.cyan],
                        ),
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [
                          BoxShadow(
                            color: colors.accent.withValues(alpha: 0.45),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 5,
            runSpacing: 6,
            children: [
              _HeroChip(
                icon: Icons.check_circle_outline_rounded,
                label: '${tasks.doneTasks.length} ${l10n.completedTasks}',
                color: colors.green,
              ),
              _HeroChip(
                icon: Icons.schedule_rounded,
                label: '${tasks.todoTasks.length} ${l10n.pendingTasks}',
                color: colors.orange,
              ),
              _HeroChip(
                icon: Icons.warning_amber_rounded,
                label: '${tasks.overdueTasks.length} ${l10n.overdue}',
                color: colors.red,
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _weekdayInitial(DateTime day, String localeName) {
    if (localeName.toLowerCase().startsWith('es')) {
      const letters = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
      return letters[(day.weekday - 1).clamp(0, 6)];
    }
    return DateFormat.E(localeName).format(day).substring(0, 1).toUpperCase();
  }

  Widget _buildWeeklyActivity(BuildContext context, TasksProvider tasks) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final days = _last7Days();
    bool sameDay(DateTime value, DateTime day) =>
        value.year == day.year &&
        value.month == day.month &&
        value.day == day.day;
    final created = [
      for (final day in days)
        tasks.tasks.where((task) => sameDay(task.createdAt, day)).length,
    ];
    final completed = [
      for (final day in days)
        tasks.tasks
            .where(
              (task) =>
                  task.completedAt != null && sameDay(task.completedAt!, day),
            )
            .length,
    ];
    final highest = [...created, ...completed].fold<int>(0, math.max);
    final scale = ChartScale.forMax(highest.toDouble(), integers: true);
    final summary =
        '${l10n.statsWeeklyActivity}. ${l10n.statsCreated}: '
        '${created.fold<int>(0, (sum, value) => sum + value)}, '
        '${l10n.statsCompleted}: '
        '${completed.fold<int>(0, (sum, value) => sum + value)}';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(BrainRadius.scale(18)),
        border: Border.all(color: colors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.statsWeeklyActivity,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              Text(
                l10n.last7Days,
                style: TextStyle(fontSize: 11.5, color: colors.textTertiary),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (highest == 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: Center(
                child: Text(
                  l10n.noData,
                  style: TextStyle(fontSize: 13, color: colors.textTertiary),
                ),
              ),
            )
          else
            Semantics(
              label: summary,
              child: SizedBox(
                height: 168,
                child: BarChart(
                  BarChartData(
                    maxY: scale.maxY,
                    alignment: BarChartAlignment.spaceAround,
                    barTouchData: BarTouchData(
                      touchTooltipData: BarTouchTooltipData(
                        tooltipRoundedRadius: 10,
                        tooltipPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        tooltipMargin: 8,
                        fitInsideHorizontally: true,
                        fitInsideVertically: true,
                        tooltipBorder: BorderSide(
                          color: colors.border.withValues(alpha: 0.6),
                        ),
                        getTooltipColor: (_) => colors.cardElevated,
                        getTooltipItem: (group, groupIndex, rod, rodIndex) {
                          final index = group.x.toInt();
                          final isCreated = rodIndex == 0;
                          final value = isCreated
                              ? created[index]
                              : completed[index];
                          return BarTooltipItem(
                            '${DateFormat.MMMEd(l10n.localeName).format(days[index])}\n',
                            TextStyle(
                              color: colors.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                            children: [
                              TextSpan(
                                text:
                                    '${isCreated ? l10n.statsCreated : l10n.statsCompleted}: $value',
                                style: TextStyle(
                                  color: isCreated
                                      ? colors.readableText(colors.blue)
                                      : colors.readableText(colors.green),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    gridData: FlGridData(
                      drawVerticalLine: false,
                      horizontalInterval: scale.interval,
                      getDrawingHorizontalLine: (_) =>
                          FlLine(color: colors.border, strokeWidth: 1),
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 24,
                          interval: 1,
                          getTitlesWidget: (value, meta) {
                            final index = value.toInt();
                            if (index < 0 || index >= days.length) {
                              return const SizedBox.shrink();
                            }
                            final isToday = index == days.length - 1;
                            return SideTitleWidget(
                              axisSide: AxisSide.bottom,
                              space: 8,
                              child: Text(
                                _weekdayInitial(days[index], l10n.localeName),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: isToday
                                      ? colors.textSecondary
                                      : colors.textTertiary,
                                  fontWeight: isToday
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: [
                      for (var index = 0; index < days.length; index++)
                        BarChartGroupData(
                          x: index,
                          barsSpace: 4,
                          barRods: [
                            BarChartRodData(
                              toY: created[index].toDouble(),
                              width: 10,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [
                                  colors.blue.withValues(alpha: 0.65),
                                  colors.blue,
                                ],
                              ),
                            ),
                            BarChartRodData(
                              toY: completed[index].toDouble(),
                              width: 10,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [
                                  colors.green.withValues(alpha: 0.65),
                                  colors.green,
                                ],
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOutCubic,
                ),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _LegendDot(color: colors.blue, label: l10n.statsCreated),
              const SizedBox(width: 18),
              _LegendDot(color: colors.green, label: l10n.statsCompleted),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrendPill extends StatelessWidget {
  final int delta;

  const _TrendPill({required this.delta});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final positive = delta >= 0;
    final baseColor = positive ? colors.green : colors.red;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: baseColor.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: baseColor.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            positive ? Icons.trending_up_rounded : Icons.trending_down_rounded,
            size: 11,
            color: baseColor,
          ),
          const SizedBox(width: 2),
          Text(
            '${positive ? '+' : ''}$delta%',
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: Color.lerp(baseColor, colors.textPrimary, 0.15),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModuleEntry {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color? tintColor;
  final String route;

  const _ModuleEntry({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.tintColor,
    required this.route,
  });
}

class _ModuleCard extends StatelessWidget {
  final _ModuleEntry module;

  const _ModuleCard({required this.module});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final radius = BorderRadius.circular(BrainRadius.scale(16));
    final tint = module.tintColor ?? module.color;
    final valueColor = Color.lerp(module.color, colors.textPrimary, 0.25)!;
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: radius,
        onTap: () => Navigator.pushNamed(context, module.route),
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.lerp(colors.card, tint, 0.20)!,
                Color.lerp(colors.card, tint, 0.04)!,
              ],
            ),
            borderRadius: radius,
            border: Border.all(color: tint.withValues(alpha: 0.28)),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 140),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: module.color.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(
                            BrainRadius.scale(10),
                          ),
                          border: Border.all(
                            color: module.color.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Icon(module.icon, size: 18, color: module.color),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.arrow_outward_rounded,
                        size: 15,
                        color: colors.textTertiary.withValues(alpha: 0.7),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    module.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                      color: valueColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    module.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    module.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: colors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _HeroChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: colors.textSecondary),
        ),
      ],
    );
  }
}
