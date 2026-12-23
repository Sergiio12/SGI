// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/events_provider.dart';
import '../../providers/finance_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../utils/format_prefs.dart';
import '../../utils/notification_service_v2.dart';
import '../../widgets/fixed_messages.dart';
import '../../widgets/settings/settings.dart';

class WidgetsScreen extends StatelessWidget {
  const WidgetsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tasksProvider = context.watch<TasksProvider>();
    final financeProvider = context.watch<FinanceProvider>();
    final eventsProvider = context.watch<EventsProvider>();
    final settings = context.watch<SettingsProvider>();
    final colors = BrainColors.of(context);
    final totalTasks = tasksProvider.totalTasks;
    final completedTasks = tasksProvider.doneTasks.length;
    final overdueTasks = tasksProvider.overdueTasks.length;

    final now = DateTime.now();
    final monthTransactions = financeProvider.getTransactionsForMonth(
      now.year,
      now.month,
    );
    final monthIncome = financeProvider.getTotalIncome(monthTransactions);
    final monthExpenses = financeProvider.getTotalExpenses(monthTransactions);
    final monthBalance = financeProvider.getBalance(monthTransactions);
    final weekStart = DateTime(
      now.year,
      now.month,
      now.day - (now.weekday - settings.weekStart + 7) % 7,
    );
    int countOccurrences(DateTime start, int days) {
      var count = 0;
      for (var i = 0; i < days; i++) {
        count += eventsProvider
            .getEventsForDate(DateTime(start.year, start.month, start.day + i))
            .length;
      }
      return count;
    }

    final todayEvents = countOccurrences(now, 1);
    final weekEvents = countOccurrences(weekStart, 7);

    return SettingsPage(
      title: l10n.widgets,
      children: [
        const _WidgetsPreviewMessage(),
        SettingsSectionHeader(title: l10n.widgetsTodaySection),
        SettingsCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.widgets_outlined,
                    color: colors.textSecondary,
                    size: 21,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.todayTasksWidget,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 14.5,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          l10n.todayTasksWidgetSubtitle,
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 12.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(BrainRadius.scale(12)),
                  border: Border.all(color: colors.hairline),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatItem(context, l10n.navTasks, '$totalTasks'),
                        _buildStatItem(
                          context,
                          l10n.completedTasks,
                          '$completedTasks',
                        ),
                        _buildStatItem(
                          context,
                          l10n.overdueTasks,
                          '$overdueTasks',
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: tasksProvider.completionRate,
                        backgroundColor: colors.border,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          colors.accent,
                        ),
                        minHeight: 8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.percentCompleted(
                        (tasksProvider.completionRate * 100).toInt(),
                      ),
                      style: TextStyle(
                        color: colors.textTertiary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SettingsSectionHeader(title: l10n.widgetsFinanceSection),
        SettingsCard(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatItem(
                context,
                l10n.financeIncome,
                FormatPrefs.formatMoneyWhole(
                  monthIncome,
                  symbol: settings.currencySymbol,
                ),
              ),
              _buildStatItem(
                context,
                l10n.financeExpense,
                FormatPrefs.formatMoneyWhole(
                  monthExpenses,
                  symbol: settings.currencySymbol,
                ),
              ),
              _buildStatItem(
                context,
                l10n.financeBalance,
                FormatPrefs.formatMoneyWhole(
                  monthBalance,
                  symbol: settings.currencySymbol,
                ),
              ),
            ],
          ),
        ),
        SettingsSectionHeader(title: l10n.widgetsCalendarSection),
        SettingsCard(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatItem(context, l10n.today, '$todayEvents'),
              _buildStatItem(context, l10n.thisWeek, '$weekEvents'),
            ],
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildStatItem(BuildContext context, String label, String value) {
    final colors = BrainColors.of(context);
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(color: colors.textTertiary, fontSize: 11.5),
        ),
      ],
    );
  }
}

class _WidgetsPreviewMessage extends StatefulWidget {
  const _WidgetsPreviewMessage();

  @override
  State<_WidgetsPreviewMessage> createState() => _WidgetsPreviewMessageState();
}

class _WidgetsPreviewMessageState extends State<_WidgetsPreviewMessage> {
  bool _dismissed = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FixedMessageStack(
      messages: [
        if (!_dismissed)
          FixedMessage(
            type: NotificationType.info,
            title: l10n.notificationTypeInfo,
            message: l10n.widgetsPreviewNotice,
            onClose: () => setState(() => _dismissed = true),
          ),
      ],
    );
  }
}
