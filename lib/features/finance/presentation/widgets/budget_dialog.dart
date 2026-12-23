// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../../config/design/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../models/monthly_budget.dart';
import '../../../../providers/finance_provider.dart';
import '../../../../providers/settings_provider.dart';
import '../shared/finance_form_field.dart';
import '../../../../utils/format_prefs.dart';
import 'finance_dialog_common.dart';

/// Lossless text for a budget input. Values are stored as cents; showing
/// `1234.56` as `1235` would silently rewrite the budget on the next save.
@visibleForTesting
String budgetAmountText(double value) {
  if (!value.isFinite || value <= 0) return '';
  final fixed = value.toStringAsFixed(2);
  return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
}

class BudgetDialog extends StatefulWidget {
  final FinanceProvider provider;
  final int year;
  final int month;

  /// Optional values used when the month has no saved budget yet, for example
  /// when reusing the previous month's budget as a starting point.
  final MonthlyBudget? seedBudget;

  const BudgetDialog({
    super.key,
    required this.provider,
    required this.year,
    required this.month,
    this.seedBudget,
  });

  @override
  State<BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetFormSnapshot {
  final String income;
  final String expenses;
  final Map<String, String> limits;

  const _BudgetFormSnapshot({
    required this.income,
    required this.expenses,
    required this.limits,
  });

  @override
  bool operator ==(Object other) =>
      other is _BudgetFormSnapshot &&
      other.income == income &&
      other.expenses == expenses &&
      _sameLimits(other.limits, limits);

  static bool _sameLimits(Map<String, String> a, Map<String, String> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    income,
    expenses,
    Object.hashAll(
      limits.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
  );
}

class _BudgetDialogState extends State<BudgetDialog> {
  late final TextEditingController _incomeController;
  late final TextEditingController _expensesController;
  final Map<String, TextEditingController> _limitControllers = {};
  final Map<String, String> _categoryNamesById = {};
  _BudgetFormSnapshot? _initialSnapshot;
  bool _lastDirty = false;
  bool _isSaving = false;
  String? _incomeError;
  String? _expensesError;
  final Map<String, String> _limitErrors = {};

  _BudgetFormSnapshot get _currentSnapshot => _BudgetFormSnapshot(
    income: _incomeController.text,
    expenses: _expensesController.text,
    limits: {
      for (final entry in _limitControllers.entries)
        entry.key: entry.value.text,
    },
  );

  bool get _hasUnsavedChanges =>
      _initialSnapshot != null && _currentSnapshot != _initialSnapshot;

  void _onFieldChanged() {
    final dirty = _hasUnsavedChanges;
    // Rebuild on every keystroke while dirty: _lastDirty can go stale when a
    // non-text control reverts the form to clean without any typing.
    if (dirty || _lastDirty) {
      _lastDirty = dirty;
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    final budget =
        widget.provider.getBudgetForMonth(widget.year, widget.month) ??
        widget.seedBudget;
    _incomeController = TextEditingController(
      text: budget != null ? budgetAmountText(budget.plannedIncome) : '',
    );
    _expensesController = TextEditingController(
      text: budget != null ? budgetAmountText(budget.plannedExpenses) : '',
    );
    _incomeController.addListener(_onFieldChanged);
    _expensesController.addListener(_onFieldChanged);
    for (final category in widget.provider.expenseCategories) {
      final limit = widget.provider.categoryLimitFor(budget, category);
      final controller = TextEditingController(
        text: limit != null ? budgetAmountText(limit) : '',
      );
      controller.addListener(_onFieldChanged);
      _limitControllers[category.id] = controller;
      _categoryNamesById[category.id] = category.name;
    }
    _initialSnapshot = _currentSnapshot;
  }

  @override
  void dispose() {
    _incomeController.dispose();
    _expensesController.dispose();
    for (final controller in _limitControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  /// An empty field means zero; anything else must be a non-negative amount.
  double? _parseAmount(TextEditingController controller) {
    final text = controller.text.trim();
    if (text.isEmpty) return 0;
    final value = FormatPrefs.parseMoney(text);
    return value != null && value >= 0 ? value : null;
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final l10n = AppLocalizations.of(context);
    final income = _parseAmount(_incomeController);
    final expenses = _parseAmount(_expensesController);
    final limits = <String, double>{};
    final limitsById = <String, double>{};
    final limitErrors = <String, String>{};
    for (final entry in _limitControllers.entries) {
      final limit = _parseAmount(entry.value);
      if (limit == null) {
        // Saving the rest as zero would silently wipe this limit.
        limitErrors[entry.key] = l10n.invalidNumber;
        continue;
      }
      if (limit > 0) {
        limitsById[entry.key] = limit;
        final name = _categoryNamesById[entry.key];
        if (name != null) limits[name] = limit;
      }
    }
    if (income == null || expenses == null || limitErrors.isNotEmpty) {
      setState(() {
        _incomeError = income == null ? l10n.invalidNumber : null;
        _expensesError = expenses == null ? l10n.invalidNumber : null;
        _limitErrors
          ..clear()
          ..addAll(limitErrors);
      });
      return;
    }
    final existing = widget.provider.getBudgetForMonth(
      widget.year,
      widget.month,
    );

    setState(() => _isSaving = true);
    final saved = await widget.provider.setBudgetForMonth(
      MonthlyBudget(
        id: existing?.id ?? const Uuid().v4(),
        year: widget.year,
        month: widget.month,
        plannedIncome: income,
        plannedExpenses: expenses,
        categoryLimits: limits,
        categoryLimitsById: limitsById,
        createdAt: existing?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (!saved) return;

    _initialSnapshot = _currentSnapshot;
    Navigator.pop(context);
  }

  Future<bool> _onWillPop() async {
    if (!_hasUnsavedChanges) return true;
    return confirmDiscardChanges(context);
  }

  InputDecoration _amountDecoration({
    required Color focusedColor,
    required String hintText,
    bool dense = false,
    String? errorText,
  }) {
    final colors = BrainColors.of(context);
    return financeInputDecoration(
      context,
      hintText: hintText,
      prefixText: '${context.read<SettingsProvider>().currencySymbol} ',
      focusedColor: focusedColor,
      dense: dense,
      errorText: errorText,
    ).copyWith(
      prefixStyle: TextStyle(
        color: dense ? colors.textTertiary : colors.textPrimary,
        fontSize: dense ? 12 : 18,
        fontWeight: dense ? FontWeight.w400 : FontWeight.w700,
      ),
      contentPadding: dense
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 10)
          : const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final currency = context.watch<SettingsProvider>().currencySymbol;
    final spentByCategory = widget.provider.expensesByCategory(
      widget.provider.getTransactionsForMonth(widget.year, widget.month),
    );
    final expenseCategories = widget.provider.expenseCategories;
    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) Navigator.pop(context);
      },
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 24,
                    decoration: BoxDecoration(
                      color: colors.blue,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      AppLocalizations.of(context).financeMonthlyBudget,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      color: colors.textSecondary,
                      size: 20,
                    ),
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).closeButtonTooltip,
                    onPressed: () => Navigator.maybePop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                DateFormat.yMMMM(
                  AppLocalizations.of(context).localeName,
                ).format(DateTime(widget.year, widget.month)),
                style: TextStyle(fontSize: 13, color: colors.textTertiary),
              ),
              const SizedBox(height: 20),
              Text(
                AppLocalizations.of(context).financePlannedIncome,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                selectAllOnFocus: false,
                textInputAction: TextInputAction.next,
                controller: _incomeController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
                decoration: _amountDecoration(
                  focusedColor: colors.green,
                  hintText: '0',
                  errorText: _incomeError,
                ),
                onChanged: (_) {
                  if (_incomeError != null) {
                    setState(() => _incomeError = null);
                  }
                },
              ),
              const SizedBox(height: 16),
              Text(
                AppLocalizations.of(context).financePlannedExpenses,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                selectAllOnFocus: false,
                textInputAction: TextInputAction.done,
                controller: _expensesController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
                decoration: _amountDecoration(
                  focusedColor: colors.red,
                  hintText: '0',
                  errorText: _expensesError,
                ),
                onChanged: (_) {
                  if (_expensesError != null) {
                    setState(() => _expensesError = null);
                  }
                },
              ),
              if (expenseCategories.isNotEmpty) ...[
                const SizedBox(height: 24),
                Row(
                  children: [
                    Icon(
                      Icons.account_balance_wallet_outlined,
                      size: 15,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context).financeCategoryLimits,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  AppLocalizations.of(context).financeCategoryLimitsHint,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.3,
                    color: colors.textTertiary,
                  ),
                ),
                const SizedBox(height: 10),
                for (final category in expenseCategories)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: Color(category.colorValue),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                category.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: colors.textPrimary,
                                ),
                              ),
                              Text(
                                FormatPrefs.formatMoneyWhole(
                                  spentByCategory[category.name] ?? 0,
                                  symbol: currency,
                                ),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colors.textTertiary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 118,
                          child: TextField(
                            selectAllOnFocus: false,
                            key: ValueKey('budget-limit-${category.name}'),
                            controller: _limitControllers[category.id],
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.textPrimary,
                            ),
                            decoration: _amountDecoration(
                              focusedColor: colors.accent,
                              hintText: AppLocalizations.of(
                                context,
                              ).financeLimit,
                              dense: true,
                              errorText: _limitErrors[category.id],
                            ),
                            onChanged: (_) {
                              if (_limitErrors.remove(category.id) != null) {
                                setState(() {});
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _isSaving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.accent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(
                    AppLocalizations.of(context).financeSaveBudget,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
