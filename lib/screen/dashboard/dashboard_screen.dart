// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/routes.dart';
import '../../models/dashboard_data.dart';
import '../../providers/books_provider.dart';
import '../../providers/dashboard_provider.dart';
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
import '../../providers/trips_provider.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../config/design/tokens.dart';
import '../../utils/responsive_helper.dart';
import '../../widgets/skeleton_card.dart';

import 'dashboard_header_widget.dart';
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

    final tasksFailed = context.select<TasksProvider, bool>(
      (p) => p.loadFailed,
    );
    final projectsFailed = context.select<ProjectsProvider, bool>(
      (p) => p.loadFailed,
    );
    final notesFailed = context.select<NotesProvider, bool>(
      (p) => p.loadFailed,
    );
    final goalsFailed = context.select<GoalsProvider, bool>((p) => p.loadFailed);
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
                  ),
                  const SizedBox(height: 16),
                  const _WeeklyReviewCard(),
                  const SizedBox(height: 22),
                  DashboardModuleOverview(onOpenTab: widget.onOpenTab),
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
