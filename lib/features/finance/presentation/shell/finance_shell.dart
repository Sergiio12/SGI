// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../config/design/app_colors.dart';
import '../../../../config/routes.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../models/finance_transaction.dart';
import '../../../../providers/finance_provider.dart';
import '../../../../providers/settings_provider.dart';
import '../patrimony/patrimony_screen.dart';
import '../recurring/recurring_transactions_screen.dart';
import '../widgets/category_manager_dialog.dart';
import '../../../../screen/stats/module_stats_screens.dart';
import '../../domain/value_objects/finance_period.dart';
import '../budget/finance_budget_view.dart';
import '../overview/finance_overview_view.dart';
import '../shared/finance_export_sheet.dart';
import '../shared/finance_import_dialog.dart';
import '../shared/finance_page_header.dart';
import '../shared/finance_period_label.dart';
import '../shared/finance_tokens.dart';
import '../shared/finance_transaction_actions.dart';
import '../transactions/finance_transactions_view.dart';
import '../../../../widgets/app_chrome.dart';

enum FinanceDestination {
  overview,
  transactions,
  budget,
  patrimony,
  analytics,
  recurring,
}

enum _FinanceSecondaryAction {
  recurring,
  categories,
  import,
  export,
  regional,
}

const Map<FinanceDestination, IconData> _destinationIcons = {
  FinanceDestination.overview: Icons.home_outlined,
  FinanceDestination.transactions: Icons.receipt_long_outlined,
  FinanceDestination.budget: Icons.account_balance_wallet_outlined,
  FinanceDestination.patrimony: Icons.savings_outlined,
  FinanceDestination.analytics: Icons.query_stats_rounded,
  FinanceDestination.recurring: Icons.autorenew_rounded,
};

class FinanceShell extends StatefulWidget {
  final String? initialTransactionId;
  final bool transactionsOnly;
  final VoidCallback? onExitToSgi;
  final FinanceDestination? initialDestination;
  final FinancePeriod? initialPeriod;

  const FinanceShell({
    super.key,
    this.initialTransactionId,
    this.transactionsOnly = false,
    this.onExitToSgi,
    this.initialDestination,
    this.initialPeriod,
  });

  @override
  State<FinanceShell> createState() => _FinanceShellState();
}

class _FinanceShellState extends State<FinanceShell> {
  late FinanceDestination _destination;
  late FinancePeriod _period;
  late FinancePeriod _budgetPeriod;
  FinanceStatsFocus _analyticsFocus = FinanceStatsFocus.overview;
  String? _pendingTransactionId;
  bool _initialTransactionOpened = false;
  final GlobalKey<FinanceTransactionsViewState> _transactionsKey =
      GlobalKey<FinanceTransactionsViewState>();

  @override
  void initState() {
    super.initState();
    _destination = widget.initialDestination ?? FinanceDestination.overview;
    _pendingTransactionId = widget.initialTransactionId;
    final settings = context.read<SettingsProvider>();
    final defaultView = settings.screenDefault('finance_view');
    final kind = switch (defaultView) {
      'daily' => FinancePeriodKind.day,
      'yearly' => FinancePeriodKind.year,
      _ => FinancePeriodKind.month,
    };
    final now = DateTime.now();
    _period =
        widget.initialPeriod ??
        FinancePeriod.forKind(
          kind,
          year: now.year,
          month: now.month,
          day: now.day,
        );
    _budgetPeriod = FinancePeriod.month(_period.year, _period.month);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<FinanceProvider>();
      if (!provider.isLoaded && !provider.loadFailed) {
        unawaited(provider.loadTransactions());
      }
    });
  }

  void _openInitialTransaction(BuildContext context, FinanceProvider provider) {
    final id = _pendingTransactionId;
    if (id == null || _initialTransactionOpened || !provider.isLoaded) return;
    _initialTransactionOpened = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final transaction = provider.getTransactionById(id);
      if (transaction != null) {
        openFinanceTransactionSheet(
          context,
          provider,
          transaction: transaction,
        );
      }
    });
  }

  void _exitToSgi(BuildContext context) {
    if (widget.onExitToSgi != null) {
      widget.onExitToSgi!.call();
      return;
    }
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.maybePop();
    } else {
      navigator.pushNamedAndRemoveUntil(AppRoutes.home, (route) => false);
    }
  }

  void _openCategories(BuildContext context, FinanceProvider provider) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: BrainColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => CategoryManagerDialog(provider: provider),
    );
  }

  Future<void> _openExport(
    BuildContext context,
    FinanceProvider provider,
    String currencySymbol,
  ) async {
    final periodTransactions = provider.transactionsForPeriod(_period);
    final transactionsState = _transactionsKey.currentState;
    final filtered =
        _destination == FinanceDestination.transactions &&
            transactionsState != null
        ? transactionsState.filteredTransactionsFor(provider)
        : periodTransactions;
    final selected =
        _destination == FinanceDestination.transactions &&
            transactionsState != null
        ? transactionsState.selectedTransactionsFor(provider)
        : const <FinanceTransaction>[];
    final l10n = AppLocalizations.of(context);
    final request = await showFinanceExportSheet(
      context,
      periodLabel: financePeriodLabel(_period, l10n),
      periodTransactions: periodTransactions,
      filteredTransactions: filtered,
      selectedTransactions: selected,
      allTransactionsCount: provider.transactions.length,
    );
    if (request == null || !context.mounted) return;
    await executeFinanceExport(
      context,
      provider: provider,
      currencySymbol: currencySymbol,
      request: request,
      periodLabel: financePeriodLabel(_period, l10n),
      periodTransactions: periodTransactions,
      filteredTransactions: filtered,
      selectedTransactions: selected,
      budgetForPeriod: _period.kind == FinancePeriodKind.month
          ? provider.getBudgetForMonth(_period.year, _period.month)
          : null,
    );
  }

  void _onSecondaryAction(
    BuildContext context,
    FinanceProvider provider,
    String currencySymbol,
    _FinanceSecondaryAction action,
  ) {
    switch (action) {
      case _FinanceSecondaryAction.recurring:
        if (MediaQuery.sizeOf(context).width >=
            FinanceTokens.desktopBreakpoint) {
          setState(() => _destination = FinanceDestination.recurring);
        } else {
          Navigator.of(context).push(
            appChromeRoute<void>(
              builder: (_) => const RecurringTransactionsScreen(),
            ),
          );
        }
        break;
      case _FinanceSecondaryAction.categories:
        _openCategories(context, provider);
        break;
      case _FinanceSecondaryAction.import:
        unawaited(importFinanceTransactions(context, provider));
        break;
      case _FinanceSecondaryAction.export:
        unawaited(_openExport(context, provider, currencySymbol));
        break;
      case _FinanceSecondaryAction.regional:
        Navigator.of(context).pushNamed(AppRoutes.regionalSettings);
        break;
    }
  }

  String _titleFor(FinanceDestination destination, AppLocalizations l10n) {
    return switch (destination) {
      FinanceDestination.overview => l10n.financeOverview,
      FinanceDestination.transactions => l10n.financeMovements,
      FinanceDestination.budget => l10n.financeBudget,
      FinanceDestination.patrimony => l10n.financePatrimony,
      FinanceDestination.analytics => l10n.financeAnalytics,
      FinanceDestination.recurring => l10n.financeRecurring,
    };
  }

  String _subtitleFor(
    FinanceDestination destination,
    AppLocalizations l10n,
    FinancePeriod period,
  ) {
    return switch (destination) {
      FinanceDestination.overview => l10n.financeTitle,
      FinanceDestination.transactions => l10n.financeTitle,
      FinanceDestination.budget => financePeriodLabel(_budgetPeriod, l10n),
      FinanceDestination.patrimony => l10n.financePatrimonyEstimated,
      FinanceDestination.analytics => l10n.statsFinanceTitle,
      FinanceDestination.recurring => l10n.financeTitle,
    };
  }

  Widget _buildSecondaryMenu(
    BuildContext context,
    FinanceProvider provider,
    String currencySymbol,
    AppLocalizations l10n,
  ) {
    final colors = BrainColors.of(context);
    PopupMenuItem<_FinanceSecondaryAction> item(
      _FinanceSecondaryAction action,
      IconData icon,
      String label,
    ) => PopupMenuItem<_FinanceSecondaryAction>(
      value: action,
      child: Row(
        children: [
          Icon(icon, size: 18, color: colors.textSecondary),
          const SizedBox(width: 10),
          Flexible(child: Text(label)),
        ],
      ),
    );
    return PopupMenuButton<_FinanceSecondaryAction>(
      tooltip: l10n.financeMore,
      onSelected: (action) =>
          _onSecondaryAction(context, provider, currencySymbol, action),
      icon: Icon(Icons.more_vert_rounded, color: colors.textSecondary),
      itemBuilder: (_) => [
        item(
          _FinanceSecondaryAction.recurring,
          Icons.autorenew_rounded,
          l10n.financeRecurring,
        ),
        item(
          _FinanceSecondaryAction.categories,
          Icons.category_outlined,
          l10n.financeCategories,
        ),
        item(
          _FinanceSecondaryAction.import,
          Icons.file_upload_outlined,
          l10n.financeImport,
        ),
        item(
          _FinanceSecondaryAction.export,
          Icons.ios_share_rounded,
          l10n.financeExportScopeTitle,
        ),
        item(
          _FinanceSecondaryAction.regional,
          Icons.tune_rounded,
          l10n.financeRegionalSettings,
        ),
      ],
    );
  }

  Widget _buildDestination(
    BuildContext context,
    FinanceProvider provider,
    String currencySymbol,
    AppLocalizations l10n,
  ) {
    final currentPeriodTransactions = provider.transactionsForPeriod(_period);
    switch (_destination) {
      case FinanceDestination.overview:
        return FinanceOverviewView(
          period: _period,
          onKindChanged: (kind) {
            setState(() {
              _period = FinancePeriod.forKind(
                kind,
                year: _period.year,
                month: _period.month,
                day: _period.day,
              );
            });
          },
          onPrevious: () => setState(() => _period = _period.previous()),
          onNext: () => setState(() => _period = _period.next()),
          onToday: () {
            final now = DateTime.now();
            setState(() {
              _period = FinancePeriod.forKind(
                _period.kind,
                year: now.year,
                month: now.month,
                day: now.day,
              );
            });
          },
          onOpenBudget: (month) => setState(() {
            _budgetPeriod = FinancePeriod.month(month.year, month.month);
            _destination = FinanceDestination.budget;
          }),
          onOpenTransactions: () =>
              setState(() => _destination = FinanceDestination.transactions),
          onOpenAnalytics: (focus) => setState(() {
            _analyticsFocus = focus;
            _destination = FinanceDestination.analytics;
          }),
          onOpenPatrimony: () =>
              setState(() => _destination = FinanceDestination.patrimony),
          onOpenRecurring: () => Navigator.of(context).push(
            appChromeRoute<void>(
              builder: (_) => const RecurringTransactionsScreen(),
            ),
          ),
          onAddTransaction: () =>
              openFinanceTransactionSheet(context, provider),
        );
      case FinanceDestination.transactions:
        return FinanceTransactionsView(
          key: _transactionsKey,
          period: _period,
          periodLabel: financePeriodLabel(_period, l10n),
          periodTransactions: currentPeriodTransactions,
          budgetForPeriod: provider.getBudgetForMonth(
            _period.year,
            _period.month,
          ),
        );
      case FinanceDestination.budget:
        return FinanceBudgetView(
          period: _budgetPeriod,
          onPeriodChanged: (period) => setState(() {
            _budgetPeriod = FinancePeriod.month(period.year, period.month);
          }),
        );
      case FinanceDestination.patrimony:
        return const PatrimonyScreen(embedded: true);
      case FinanceDestination.analytics:
        return FinanceStatsScreen(
          embedded: true,
          focus: _analyticsFocus,
          initialYear: _period.year,
        );
      case FinanceDestination.recurring:
        return const RecurringTransactionsScreen(embedded: true);
    }
  }

  Widget _buildBottomNav(
    BuildContext context,
    List<FinanceDestination> destinations,
  ) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final icons = _destinationIcons;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (final destination in destinations)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: _destination == destination,
                  label: _titleFor(destination, l10n),
                  child: InkWell(
                    key: ValueKey('finance-nav-${destination.name}'),
                    onTap: () => setState(() => _destination = destination),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 60),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 2,
                          vertical: 6,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              icons[destination],
                              size: 21,
                              color: _destination == destination
                                  ? colors.accentText
                                  : colors.textTertiary,
                            ),
                            const SizedBox(height: 3),
                            ExcludeSemantics(
                              child: Text(
                                _titleFor(destination, l10n),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: _destination == destination
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: _destination == destination
                                      ? colors.accentText
                                      : colors.textTertiary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildExitButton(
    BuildContext context,
    BrainColors colors,
    AppLocalizations l10n,
  ) {
    return IconButton(
      tooltip: l10n.financeBackToSgi,
      onPressed: () => _exitToSgi(context),
      constraints: const BoxConstraints(
        minWidth: FinanceTokens.minTouchTarget,
        minHeight: FinanceTokens.minTouchTarget,
      ),
      icon: Icon(Icons.arrow_back_rounded, color: colors.textSecondary),
    );
  }

  Widget _buildMainContent(Widget header, Widget body) {
    return Expanded(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: FinanceTokens.maxContentWidth,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [header, Expanded(child: body)],
          ),
        ),
      ),
    );
  }

  Widget _buildSidebar(
    BuildContext context,
    FinanceProvider provider,
    String currencySymbol,
    AppLocalizations l10n, {
    required bool compact,
  }) {
    final colors = BrainColors.of(context);
    const destinations = [
      FinanceDestination.overview,
      FinanceDestination.transactions,
      FinanceDestination.budget,
      FinanceDestination.patrimony,
      FinanceDestination.analytics,
      FinanceDestination.recurring,
    ];
    final icons = _destinationIcons;
    Widget destinationItem(FinanceDestination destination) {
      final selected = _destination == destination;
      final label = _titleFor(destination, l10n);
      final tile = Material(
        color: selected ? colors.accentContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: ValueKey('finance-nav-${destination.name}'),
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _destination = destination),
          child: Container(
            constraints: BoxConstraints(
              minHeight: compact
                  ? FinanceTokens.minTouchTarget
                  : FinanceTokens.minTouchTargetLarge,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 2 : 12,
              vertical: compact ? 4 : 8,
            ),
            child: compact
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        icons[destination],
                        size: 21,
                        color: selected
                            ? colors.accentText
                            : colors.textSecondary,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: selected
                              ? colors.accentText
                              : colors.textSecondary,
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Icon(
                        icons[destination],
                        size: 21,
                        color: selected
                            ? colors.accentText
                            : colors.textSecondary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: selected
                                ? colors.accentText
                                : colors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      );
      if (!compact) return tile;
      return Tooltip(
        message: label,
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: tile,
        ),
      );
    }

    Widget secondaryItem(
      _FinanceSecondaryAction action,
      IconData icon,
      String label,
    ) {
      final tile = Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () =>
              _onSecondaryAction(context, provider, currencySymbol, action),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 0 : 12,
              vertical: 6,
            ),
            child: Row(
              mainAxisAlignment: compact
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.start,
              children: [
                Icon(icon, size: 19, color: colors.textSecondary),
                if (!compact) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
      if (!compact) return tile;
      return Tooltip(
        message: label,
        child: Semantics(button: true, label: label, child: tile),
      );
    }

    return Container(
      width: compact
          ? FinanceTokens.compactRailWidth
          : FinanceTokens.sidebarWidth,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(right: BorderSide(color: colors.hairline)),
      ),
      child: SafeArea(
        child: ListView(
          cacheExtent: 2000,
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 6 : 12,
            vertical: 12,
          ),
          children: [
            if (!compact)
              Row(
                children: [
                  _buildExitButton(context, colors, l10n),
                  const SizedBox(width: 2),
                  Expanded(
                    child: Text(
                      l10n.financeTitle,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ],
              )
            else
              _buildExitButton(context, colors, l10n),
            const SizedBox(height: 8),
            for (final destination in destinations)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: destinationItem(destination),
              ),
            if (!compact) ...[
              const SizedBox(height: 10),
              Divider(color: colors.hairline, height: 1),
              const SizedBox(height: 8),
              secondaryItem(
                _FinanceSecondaryAction.categories,
                Icons.category_outlined,
                l10n.financeCategories,
              ),
              secondaryItem(
                _FinanceSecondaryAction.export,
                Icons.ios_share_rounded,
                l10n.financeExportScopeTitle,
              ),
              secondaryItem(
                _FinanceSecondaryAction.regional,
                Icons.tune_rounded,
                l10n.financeRegionalSettings,
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final currencySymbol = context.select<SettingsProvider, String>(
      (settings) => settings.currencySymbol,
    );
    final l10n = AppLocalizations.of(context);
    _openInitialTransaction(context, provider);

    if (widget.transactionsOnly) {
      final period = _period;
      return Scaffold(
        backgroundColor: BrainColors.of(context).scaffoldBackground,
        appBar: AppBar(title: Text(l10n.financeTransactions)),
        floatingActionButton: FloatingActionButton(
          tooltip: l10n.financeAdd,
          onPressed: () => openFinanceTransactionSheet(context, provider),
          child: const Icon(Icons.add_rounded),
        ),
        body: SafeArea(
          top: false,
          child: FinanceTransactionsView(
            period: period,
            periodLabel: financePeriodLabel(period, l10n),
            periodTransactions: provider.transactionsForPeriod(period),
            budgetForPeriod: provider.getBudgetForMonth(
              period.year,
              period.month,
            ),
          ),
        ),
      );
    }

    final header = FinancePageHeader(
      title: _titleFor(_destination, l10n),
      subtitle: _subtitleFor(_destination, l10n, _period),
      onBackToSgi: () => _exitToSgi(context),
      actions: [
        if (_destination == FinanceDestination.overview ||
            _destination == FinanceDestination.transactions)
          IconButton(
            tooltip: l10n.financeAdd,
            onPressed: () => openFinanceTransactionSheet(context, provider),
            icon: const Icon(Icons.add_rounded),
          ),
        _buildSecondaryMenu(context, provider, currencySymbol, l10n),
      ],
    );
    final body = _buildDestination(context, provider, currencySymbol, l10n);
    // The primary add action lives in the page header (and empty states) so a
    // floating button can never cover list rows or the bottom navigation.
    const Widget? fab = null;
    const mobileDestinations = [
      FinanceDestination.overview,
      FinanceDestination.transactions,
      FinanceDestination.budget,
      FinanceDestination.patrimony,
      FinanceDestination.analytics,
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width >= FinanceTokens.desktopBreakpoint) {
          return Scaffold(
            backgroundColor: BrainColors.of(context).scaffoldBackground,
            floatingActionButton: fab,
            body: SafeArea(
              child: Row(
              children: [
                _buildSidebar(
                  context,
                  provider,
                  currencySymbol,
                  l10n,
                  compact: false,
                ),
                _buildMainContent(header, body),
              ],
            ),
            ),
          );
        }
        if (width >= FinanceTokens.mobileBreakpoint) {
          return Scaffold(
            backgroundColor: BrainColors.of(context).scaffoldBackground,
            floatingActionButton: fab,
            body: SafeArea(
              child: Row(
              children: [
                _buildSidebar(
                  context,
                  provider,
                  currencySymbol,
                  l10n,
                  compact: true,
                ),
                _buildMainContent(header, body),
              ],
            ),
            ),
          );
        }
        return Scaffold(
          backgroundColor: BrainColors.of(context).scaffoldBackground,
          floatingActionButton: fab,
          bottomNavigationBar: _buildBottomNav(context, mobileDestinations),
          body: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                Expanded(child: body),
              ],
            ),
          ),
        );
      },
    );
  }
}
