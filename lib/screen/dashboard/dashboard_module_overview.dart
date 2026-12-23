// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../config/navigation_tabs.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/books_provider.dart';
import '../../providers/diary_provider.dart';
import '../../providers/events_provider.dart';
import '../../providers/finance_provider.dart';
import '../../providers/gym_provider.dart';
import '../../providers/media_provider.dart';
import '../../providers/game_provider.dart';
import '../../providers/medications_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/trips_provider.dart';
import '../../utils/format_prefs.dart';

/// One compact card with the most useful number of a module.
///
/// The dashboard already owns the task/project/goal/note summaries; this block
/// brings the collections that used to require opening each tab just to know
/// whether they had anything new.
class DashboardModuleOverview extends StatelessWidget {
  final ValueChanged<String>? onOpenTab;

  const DashboardModuleOverview({super.key, this.onOpenTab});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final now = DateTime.now();
    final currency = context.select<SettingsProvider, String>(
      (settings) => settings.currencySymbol,
    );

    final finance = context.watch<FinanceProvider>();
    final diary = context.watch<DiaryProvider>();
    final books = context.watch<BooksProvider>();
    final media = context.watch<MediaProvider>();
    final games = context.watch<GameProvider>();
    final events = context.watch<EventsProvider>();
    final trips = context.watch<TripsProvider>();
    final gym = context.watch<GymProvider>();
    final medications = context.watch<MedicationsProvider>();

    final monthTransactions = finance.getTransactionsForMonth(
      now.year,
      now.month,
    );
    final income = finance.getTotalIncome(monthTransactions);
    final expenses = finance.getTotalExpenses(monthTransactions);
    final balance = finance.getBalance(monthTransactions);
    final weekStart = DateTime(now.year, now.month, now.day);
    final todayEvents = events.getEventsForDate(weekStart).length;
    var eventsThisWeek = 0;
    for (var day = 0; day < 7; day++) {
      eventsThisWeek += events
          .getEventsForDate(weekStart.add(Duration(days: day)))
          .length;
    }

    final loading = l10n.dashboardModuleLoading;
    final empty = l10n.dashboardModuleEmpty;
    String detail(bool isLoaded, bool isEmpty, String value) => !isLoaded
        ? loading
        : isEmpty
        ? empty
        : value;

    final stats = <_ModuleStat>[
      _ModuleStat(
        id: 'finance',
        title: AppNavTabs.byId('finance').label(l10n),
        icon: AppNavTabs.byId('finance').icon,
        color: colors.green,
        value: FormatPrefs.formatMoney(balance, symbol: currency),
        label: l10n.dashboardFinanceBalance,
        detail: detail(
          finance.isLoaded,
          monthTransactions.isEmpty,
          '${l10n.dashboardFinanceIncome} '
          '${FormatPrefs.formatMoneyWhole(income, symbol: currency)} · '
          '${l10n.dashboardFinanceExpenses} '
          '${FormatPrefs.formatMoneyWhole(expenses, symbol: currency)}',
        ),
        loaded: finance.isLoaded,
      ),
      _ModuleStat(
        id: 'diary',
        title: AppNavTabs.byId('diary').label(l10n),
        icon: AppNavTabs.byId('diary').icon,
        color: colors.cyan,
        value: '${diary.entries.length}',
        label: l10n.dashboardModuleEntries,
        detail: detail(
          diary.isLoaded,
          diary.entries.isEmpty,
          l10n.dashboardDiaryWords(diary.wordsThisMonth),
        ),
        loaded: diary.isLoaded,
      ),
      _ModuleStat(
        id: 'books',
        title: AppNavTabs.byId('books').label(l10n),
        icon: AppNavTabs.byId('books').icon,
        color: colors.orange,
        value: '${books.readingItems.length}',
        label: l10n.dashboardModuleReading,
        detail: detail(
          books.isLoaded,
          books.items.isEmpty,
          l10n.dashboardModuleOfTotal(
            books.readingItems.length,
            books.items.length,
          ),
        ),
        loaded: books.isLoaded,
      ),
      _ModuleStat(
        id: 'media',
        title: AppNavTabs.byId('media').label(l10n),
        icon: AppNavTabs.byId('media').icon,
        color: colors.pink,
        value: '${media.watchingItems.length}',
        label: l10n.dashboardModuleInProgress,
        detail: detail(
          media.isLoaded,
          media.items.isEmpty,
          l10n.dashboardModuleOfTotal(
            media.watchingItems.length,
            media.items.length,
          ),
        ),
        loaded: media.isLoaded,
      ),
      _ModuleStat(
        id: 'games',
        title: AppNavTabs.byId('games').label(l10n),
        icon: AppNavTabs.byId('games').icon,
        color: colors.purple,
        value: '${games.playingItems.length}',
        label: l10n.dashboardModuleInProgress,
        detail: detail(
          games.isLoaded,
          games.items.isEmpty,
          l10n.dashboardModuleOfTotal(
            games.playingItems.length,
            games.items.length,
          ),
        ),
        loaded: games.isLoaded,
      ),
      _ModuleStat(
        id: 'calendar',
        title: AppNavTabs.byId('calendar').label(l10n),
        icon: AppNavTabs.byId('calendar').icon,
        color: colors.blue,
        value: '$eventsThisWeek',
        label: l10n.dashboardModuleEvents,
        detail: detail(
          events.isLoaded,
          eventsThisWeek == 0,
          todayEvents > 0
              ? '${l10n.today}: $todayEvents'
              : l10n.dashboardModuleThisWeek,
        ),
        loaded: events.isLoaded,
      ),
      _ModuleStat(
        id: 'trips',
        title: AppNavTabs.byId('trips').label(l10n),
        icon: AppNavTabs.byId('trips').icon,
        color: colors.accent,
        value: '${trips.upcomingTrips.length}',
        label: l10n.dashboardModuleUpcoming,
        detail: detail(
          trips.isLoaded,
          trips.trips.isEmpty,
          l10n.dashboardModuleOfTotal(
            trips.upcomingTrips.length,
            trips.totalTrips,
          ),
        ),
        loaded: trips.isLoaded,
      ),
      _ModuleStat(
        id: 'gym',
        title: AppNavTabs.byId('gym').label(l10n),
        icon: AppNavTabs.byId('gym').icon,
        color: colors.red,
        value: '${gym.thisWeekEntries.length}',
        label: l10n.dashboardModuleSessions,
        detail: detail(
          gym.isLoaded,
          gym.entries.isEmpty,
          l10n.dashboardGymMinutes(gym.minutesThisWeek),
        ),
        loaded: gym.isLoaded,
      ),
      _ModuleStat(
        id: 'medications',
        title: AppNavTabs.byId('medications').label(l10n),
        icon: AppNavTabs.byId('medications').icon,
        color: colors.yellow,
        value: '${medications.todayCount}',
        label: l10n.dashboardModuleDosesToday,
        detail: detail(
          medications.isLoaded,
          medications.intakes.isEmpty,
          l10n.dashboardMedicationsWeek(medications.thisWeekCount),
        ),
        loaded: medications.isLoaded,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.apps_rounded, color: colors.accentText, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.dashboardModuleOverview,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.3,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.dashboardModuleOverviewSubtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
                      color: colors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 4
                : constraints.maxWidth >= 600
                ? 3
                : 2;
            const gap = 10.0;
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final stat in stats)
                  SizedBox(
                    width: width,
                    child: _ModuleCard(
                      stat: stat,
                      onTap: onOpenTab == null
                          ? null
                          : () => onOpenTab!(stat.id),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ModuleStat {
  final String id;
  final String title;
  final IconData icon;
  final Color color;
  final String value;
  final String label;
  final String detail;
  final bool loaded;

  const _ModuleStat({
    required this.id,
    required this.title,
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    required this.detail,
    required this.loaded,
  });
}

class _ModuleCard extends StatelessWidget {
  final _ModuleStat stat;
  final VoidCallback? onTap;

  const _ModuleCard({required this.stat, this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Semantics(
      button: onTap != null,
      label: stat.title,
      value: stat.loaded ? '${stat.value} ${stat.label}' : null,
      child: Material(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: ValueKey('dashboard-module-${stat.id}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            constraints: const BoxConstraints(minHeight: 108),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: stat.color.withValues(alpha: 0.18)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: stat.color.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(stat.icon, size: 16, color: stat.color),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        stat.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                    if (onTap != null)
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 15,
                        color: colors.textTertiary,
                      ),
                  ],
                ),
                const SizedBox(height: 9),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      stat.loaded ? stat.value : '…',
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 21,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  stat.loaded && stat.detail.isNotEmpty
                      ? '${stat.label} · ${stat.detail}'
                      : stat.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    height: 1.3,
                    color: stat.loaded
                        ? colors.textTertiary
                        : colors.textTertiary.withValues(alpha: 0.65),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
