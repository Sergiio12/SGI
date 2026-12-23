// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../config/design/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../models/finance_category_model.dart';
import '../../../../models/finance_transaction.dart';
import '../../../../models/recurring_transaction.dart';
import '../../../../providers/finance_provider.dart';
import '../../../../providers/settings_provider.dart';
import '../../../../utils/format_prefs.dart';
import '../../data/category_defaults.dart';
import '../shared/finance_surface.dart';
import '../shared/money_text.dart';
import '../../../../utils/notification_service_v2.dart';
import '../../../../utils/localization.dart';
import '../../../../utils/status_helpers.dart';
import '../../../../widgets/app_text_form_field.dart';
import '../../../../widgets/field_error_text.dart';
import '../../../../widgets/load_error_screen.dart';
import '../../../../widgets/paginated_list_view.dart';
import '../../../../widgets/selectable_card.dart';
import '../../../../widgets/selection_header.dart';
import '../../../../utils/app_pickers.dart';

class RecurringTransactionsScreen extends StatefulWidget {
  /// Embedded inside the finance shell: no own Scaffold/AppBar/FAB.
  final bool embedded;

  const RecurringTransactionsScreen({super.key, this.embedded = false});

  @override
  State<RecurringTransactionsScreen> createState() =>
      _RecurringTransactionsScreenState();
}

class _RecurringTransactionsScreenState
    extends State<RecurringTransactionsScreen> {
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  void _enterSelection(String id) {
    setState(() {
      _selectionMode = true;
      _selectedIds.add(id);
    });
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) _selectionMode = false;
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _toggleSelectAll(List<RecurringTransaction> rules) {
    setState(() {
      final all =
          rules.isNotEmpty &&
          rules.every((rule) => _selectedIds.contains(rule.id));
      if (all) {
        _selectedIds.removeAll(rules.map((rule) => rule.id));
        if (_selectedIds.isEmpty) _selectionMode = false;
      } else {
        _selectionMode = true;
        _selectedIds.addAll(rules.map((rule) => rule.id));
      }
    });
  }

  Future<void> _toggleActiveSelected(
    FinanceProvider provider,
    List<RecurringTransaction> rules,
  ) async {
    final selected = rules
        .where((rule) => _selectedIds.contains(rule.id))
        .toList();
    if (selected.isEmpty) return;
    final pauseAll = selected.every((rule) => rule.isActive);
    for (final rule in selected) {
      if (rule.isActive == pauseAll) {
        await provider.toggleRecurringActive(rule.id);
      }
    }
    if (!mounted) return;
    _exitSelectionMode();
  }

  Future<void> _deleteSelected(
    FinanceProvider provider,
    List<RecurringTransaction> rules,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDeleteConfirmation(context);
    if (!confirmed) return;
    final selected = rules
        .where((rule) => _selectedIds.contains(rule.id))
        .toList();
    if (selected.isEmpty) return;
    final deleted = await provider.deleteRecurrings(
      selected.map((rule) => rule.id),
    );
    if (!deleted || !mounted) return;
    _exitSelectionMode();
    showSuccessNotification(
      l10n.financeRecurringDeleted,
      actionLabel: l10n.undo,
      onAction: () {
        for (final rule in selected) {
          provider.restoreRecurring(rule);
        }
      },
    );
  }

  Future<void> _showRecurringForm(
    BuildContext context,
    FinanceProvider provider, {
    RecurringTransaction? existing,
  }) async {
    final draft = await showModalBottomSheet<_RecurringDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) =>
          _RecurringForm(categories: provider.categories, existing: existing),
    );
    if (draft == null || !context.mounted) return;

    final AppLocalizations l10n = AppLocalizations.of(context);
    if (existing == null) {
      final result = await provider.addRecurring(
        amount: draft.amount,
        type: draft.type,
        category: draft.category,
        categoryId: draft.categoryId,
        description: draft.description,
        notes: draft.notes,
        frequency: draft.frequency,
        interval: draft.interval,
        startDate: draft.startDate,
        endDate: draft.endDate,
      );
      if (!context.mounted) return;
      if (result.isSuccess) {
        showSuccessNotification(l10n.financeRecurringSaved);
      }
      return;
    }

    final nextOccurrence = existing.nextOccurrence.isBefore(draft.startDate)
        ? draft.startDate
        : existing.nextOccurrence;
    final draftEndDate = draft.endDate;
    final wasFinished =
        existing.endDate != null &&
        existing.nextOccurrence.isAfter(existing.endDate!);
    final canRun =
        draftEndDate == null || !nextOccurrence.isAfter(draftEndDate);
    final updated = existing.copyWith(
      amount: draft.amount,
      type: draft.type,
      category: draft.category,
      categoryId: draft.categoryId,
      description: draft.description,
      notes: draft.notes,
      frequency: draft.frequency,
      interval: draft.interval,
      startDate: draft.startDate,
      endDate: draft.endDate,
      clearEndDate: draft.endDate == null,
      nextOccurrence: nextOccurrence,
      // Extending the end date of an already finished series revives it.
      isActive: canRun && (existing.isActive || wasFinished),
    );
    final result = await provider.updateRecurring(updated);
    if (!context.mounted) return;
    if (result.isSuccess) {
      showSuccessNotification(l10n.financeRecurringSaved);
    } else {
      showErrorDialog(l10n.errorOccurred);
    }
  }

  Future<void> _deleteRecurring(
    BuildContext context,
    FinanceProvider provider,
    RecurringTransaction recurring,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.financeDeleteRecurringTitle),
        content: Text(l10n.financeDeleteRecurringConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final deleted = await provider.deleteRecurring(recurring.id);
    if (!deleted || !context.mounted) return;
    showSuccessNotification(
      l10n.financeRecurringDeleted,
      actionLabel: l10n.undo,
      onAction: () => provider.restoreRecurring(recurring),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);

    final Widget body = SafeArea(
      top: false,
      child: Consumer2<FinanceProvider, SettingsProvider>(
        builder: (context, provider, settings, _) {
          if (provider.loadFailed) {
            return LoadErrorView(onRetry: provider.loadTransactions);
          }
          if (!provider.isLoaded) {
            return const Center(child: CircularProgressIndicator());
          }

          // Active rules first so the ones that still create transactions
          // are not buried below paused series.
          final rules = [...provider.recurringTransactions]
            ..sort((a, b) {
              if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
              return a.nextOccurrence.compareTo(b.nextOccurrence);
            });
          if (rules.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.autorenew_rounded,
                        size: 52,
                        color: colors.textTertiary,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        l10n.financeNoRecurring,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.financeNoRecurringMsg,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          final selectedRules = rules
              .where((rule) => _selectedIds.contains(rule.id))
              .toList();
          final pauseAll =
              selectedRules.isNotEmpty &&
              selectedRules.every((rule) => rule.isActive);
          return SelectionScaffold(
            count: _selectedIds.length,
            onClear: _exitSelectionMode,
            allSelected:
                rules.isNotEmpty &&
                rules.every((rule) => _selectedIds.contains(rule.id)),
            onSelectAll: () => _toggleSelectAll(rules),
            actions: [
              SelectionAction(
                icon: pauseAll ? Icons.pause_rounded : Icons.play_arrow_rounded,
                label: pauseAll ? l10n.pause : l10n.resume,
                color: pauseAll ? colors.orange : colors.green,
                onPressed: () => _toggleActiveSelected(provider, rules),
              ),
              SelectionAction(
                icon: Icons.delete_outline,
                label: l10n.delete,
                color: colors.red,
                onPressed: () => _deleteSelected(provider, rules),
              ),
            ],
            child: PaginatedListView<RecurringTransaction>(
              items: rules,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              onRefresh: provider.loadTransactions,
              itemBuilder: (context, rule) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SelectableCard(
                  selectionMode: _selectionMode,
                  selected: _selectedIds.contains(rule.id),
                  onLongPress: () => _enterSelection(rule.id),
                  onSelect: () => _toggleSelection(rule.id),
                  child: _RecurringRuleTile(
                    recurring: rule,
                    currencySymbol: settings.currencySymbol,
                    onToggle: () => provider.toggleRecurringActive(rule.id),
                    onEdit: () =>
                        _showRecurringForm(context, provider, existing: rule),
                    onDelete: () => _deleteRecurring(context, provider, rule),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    if (widget.embedded) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Align(
              alignment: Alignment.centerRight,
              child: Consumer<FinanceProvider>(
                builder: (context, provider, _) => FilledButton.icon(
                  onPressed: provider.isLoaded
                      ? () => _showRecurringForm(context, provider)
                      : null,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(l10n.financeNewRecurring),
                ),
              ),
            ),
          ),
          Expanded(child: body),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.financeRecurringTransactions)),
      floatingActionButton: Consumer<FinanceProvider>(
        builder: (context, provider, _) => FloatingActionButton.extended(
          onPressed: provider.isLoaded
              ? () => _showRecurringForm(context, provider)
              : null,
          icon: const Icon(Icons.add_rounded),
          label: Text(l10n.financeNewRecurring),
        ),
      ),
      body: SafeArea(top: false, child: body),
    );
  }
}

class _RecurringRuleTile extends StatelessWidget {
  const _RecurringRuleTile({
    required this.recurring,
    required this.currencySymbol,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final RecurringTransaction recurring;
  final String currencySymbol;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final locale = l10n.localeName;
    final frequency = switch (recurring.frequency) {
      RecurrenceFrequency.daily => l10n.financeFreqDaily,
      RecurrenceFrequency.weekly => l10n.financeFreqWeekly,
      RecurrenceFrequency.monthly => l10n.financeFreqMonthly,
      RecurrenceFrequency.yearly => l10n.financeFreqYearly,
    };
    final period = switch (recurring.frequency) {
      RecurrenceFrequency.daily => l10n.financePeriodDays,
      RecurrenceFrequency.weekly => l10n.financePeriodWeeks,
      RecurrenceFrequency.monthly => l10n.financePeriodMonths,
      RecurrenceFrequency.yearly => l10n.financePeriodYears,
    };
    final repeatLabel = recurring.interval == 1
        ? frequency
        : '${l10n.financeRepeatEvery} ${recurring.interval} $period';
    final nextDate = DateFormat.yMMMd(locale).format(recurring.nextOccurrence);
    final title = recurring.description.trim().isEmpty
        ? recurring.category
        : recurring.description.trim();
    final finished =
        !recurring.isActive &&
        recurring.endDate != null &&
        recurring.nextOccurrence.isAfter(recurring.endDate!);
    final statusLabel = recurring.isActive
        ? l10n.financeActiveRule
        : finished
        ? l10n.financeFinishedRule
        : l10n.financePausedRule;
    final statusColor = recurring.isActive
        ? colors.green
        : finished
        ? colors.textSecondary
        : colors.orange;
    final amountColor = colors.readableText(
      recurring.type == TransactionType.income ? colors.green : colors.red,
    );

    Widget metadataChip(String text, {IconData? icon}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colors.surfaceVariant,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: colors.textSecondary),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              softWrap: true,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: colors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );

    return FinanceSurface(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color:
                      (recurring.type == TransactionType.income
                              ? colors.green
                              : colors.red)
                          .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  recurring.type == TransactionType.income
                      ? Icons.arrow_downward_rounded
                      : Icons.arrow_upward_rounded,
                  color: recurring.type == TransactionType.income
                      ? colors.green
                      : colors.red,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    title,
                    softWrap: true,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: MoneyText(
                  recurring.type == TransactionType.income
                      ? recurring.amount
                      : -recurring.amount,
                  currencySymbol: currencySymbol,
                  signed: true,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: amountColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              metadataChip(recurring.category, icon: Icons.category_outlined),
              metadataChip(repeatLabel, icon: Icons.repeat_rounded),
              metadataChip(
                statusLabel,
                icon: recurring.isActive
                    ? Icons.play_circle_outline_rounded
                    : finished
                    ? Icons.check_circle_outline_rounded
                    : Icons.pause_circle_outline_rounded,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.event_outlined,
                  size: 15,
                  color: colors.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${l10n.financeNext}: $nextDate',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Semantics(
                label: recurring.isActive
                    ? l10n.financePause
                    : l10n.financeResume,
                child: Switch(
                  value: recurring.isActive,
                  onChanged: (_) => onToggle(),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  recurring.isActive ? l10n.financePause : l10n.financeResume,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: l10n.financeRecurringTransactions,
                onSelected: (action) {
                  if (action == 'edit') onEdit();
                  if (action == 'delete') onDelete();
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'edit',
                    child: Text(l10n.financeEditRecurring),
                  ),
                  PopupMenuItem(value: 'delete', child: Text(l10n.delete)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecurringDraft {
  const _RecurringDraft({
    required this.amount,
    required this.type,
    required this.category,
    required this.categoryId,
    required this.description,
    required this.notes,
    required this.frequency,
    required this.interval,
    required this.startDate,
    required this.endDate,
  });

  final double amount;
  final TransactionType type;
  final String category;
  final String? categoryId;
  final String description;
  final String notes;
  final RecurrenceFrequency frequency;
  final int interval;
  final DateTime startDate;
  final DateTime? endDate;
}

class _RecurringForm extends StatefulWidget {
  const _RecurringForm({required this.categories, this.existing});

  final List<FinanceCategoryModel> categories;
  final RecurringTransaction? existing;

  @override
  State<_RecurringForm> createState() => _RecurringFormState();
}

class _RecurringFormState extends State<_RecurringForm> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _notesController = TextEditingController();
  final _intervalController = TextEditingController(text: '1');

  TransactionType _type = TransactionType.expense;
  RecurrenceFrequency _frequency = RecurrenceFrequency.monthly;
  String? _category;
  DateTime _startDate = DateTime.now();
  DateTime? _endDate;
  String? _dateError;
  final GlobalKey _dateFieldKey = GlobalKey();

  List<FinanceCategoryModel> get _availableCategories =>
      widget.categories.where((category) => category.type == _type).toList();

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _type = existing.type;
      _frequency = existing.frequency;
      _amountController.text = existing.amount.toString();
      _descriptionController.text = existing.description;
      _notesController.text = existing.notes;
      _intervalController.text = existing.interval.toString();
      _startDate = existing.startDate;
      _endDate = existing.endDate;
    }
    final categories = _availableCategories;
    _category = existing?.category.isNotEmpty == true
        ? existing!.category
        : (categories.isEmpty ? null : categories.first.name);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    _notesController.dispose();
    _intervalController.dispose();
    super.dispose();
  }

  String _frequencyLabel(AppLocalizations l10n, RecurrenceFrequency value) {
    return switch (value) {
      RecurrenceFrequency.daily => l10n.financeFreqDaily,
      RecurrenceFrequency.weekly => l10n.financeFreqWeekly,
      RecurrenceFrequency.monthly => l10n.financeFreqMonthly,
      RecurrenceFrequency.yearly => l10n.financeFreqYearly,
    };
  }

  String _periodLabel(AppLocalizations l10n) {
    return switch (_frequency) {
      RecurrenceFrequency.daily => l10n.financePeriodDays,
      RecurrenceFrequency.weekly => l10n.financePeriodWeeks,
      RecurrenceFrequency.monthly => l10n.financePeriodMonths,
      RecurrenceFrequency.yearly => l10n.financePeriodYears,
    };
  }

  Future<DateTime?> _pickDate(DateTime initialDate) {
    return showAppDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_endDate != null && _endDate!.isBefore(_startDate)) {
      setState(() => _dateError = l10n.financeEndDateBeforeStart);
      revealValidationError(_dateFieldKey);
      return;
    }
    final amount = FormatPrefs.parseMoney(_amountController.text);
    if (amount == null || amount <= 0) return;
    final interval = int.parse(_intervalController.text.trim());
    final categories = _availableCategories;
    final fallbackCategory = FinanceCategoryDefaults.localizedDefaultCategoryName(
      _type == TransactionType.expense
          ? 'cat_expense_other'
          : 'cat_income_other',
      currentLocalizations(),
    );
    final category =
        _category ??
        (categories.isEmpty ? (fallbackCategory ?? '') : categories.first.name);
    String? categoryId;
    for (final option in categories) {
      if (option.name == category) {
        categoryId = option.id;
        break;
      }
    }
    Navigator.of(context).pop(
      _RecurringDraft(
        amount: amount,
        type: _type,
        category: category,
        categoryId: categoryId,
        description: _descriptionController.text.trim(),
        notes: _notesController.text.trim(),
        frequency: _frequency,
        interval: interval,
        startDate: _startDate,
        endDate: _endDate,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final categories = _availableCategories;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.existing == null
                      ? l10n.financeNewRecurring
                      : l10n.financeEditRecurring,
                  style: TextStyle(
                    color: BrainColors.of(context).textPrimary,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                SegmentedButton<TransactionType>(
                  segments: [
                    ButtonSegment(
                      value: TransactionType.expense,
                      label: Text(l10n.financeTypeExpense),
                    ),
                    ButtonSegment(
                      value: TransactionType.income,
                      label: Text(l10n.financeTypeIncome),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (selected) {
                    setState(() {
                      _type = selected.first;
                      final options = _availableCategories;
                      _category = options.isEmpty ? null : options.first.name;
                    });
                  },
                ),
                const SizedBox(height: 12),
                AppTextFormField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: l10n.financeAmount,
                    prefixText:
                        '${context.read<SettingsProvider>().currencySymbol} ',
                  ),
                  validator: (value) {
                    final amount = FormatPrefs.parseMoney(value);
                    return amount != null && amount > 0
                        ? null
                        : l10n.financeInvalidAmount;
                  },
                ),
                const SizedBox(height: 12),
                AppTextFormField(
                  controller: _descriptionController,
                  maxLength: 40,
                  decoration: InputDecoration(
                    labelText: l10n.financeDescription,
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                AppTextFormField(
                  controller: _notesController,
                  maxLength: 500,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: l10n.notes,
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                if (categories.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: _category ?? categories.first.name,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: l10n.financeCategory,
                    ),
                    items: [
                      if (_category != null &&
                          !categories.any(
                            (category) => category.name == _category,
                          ))
                        DropdownMenuItem<String>(
                          value: _category,
                          child: Text(
                            _category!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ...categories.map(
                        (category) => DropdownMenuItem<String>(
                          value: category.name,
                          child: Text(
                            category.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (value) => setState(() => _category = value),
                  ),
                const SizedBox(height: 12),
                DropdownButtonFormField<RecurrenceFrequency>(
                  initialValue: _frequency,
                  decoration: InputDecoration(labelText: l10n.financeFrequency),
                  items: RecurrenceFrequency.values
                      .map(
                        (value) => DropdownMenuItem(
                          value: value,
                          child: Text(_frequencyLabel(l10n, value)),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _frequency = value);
                  },
                ),
                const SizedBox(height: 12),
                AppTextFormField(
                  controller: _intervalController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText:
                        '${l10n.financeRepeatEvery} (${_periodLabel(l10n)})',
                  ),
                  validator: (value) {
                    final interval = int.tryParse((value ?? '').trim());
                    return interval != null &&
                            interval > 0 &&
                            interval <= RecurringTransaction.maxInterval
                        ? null
                        : l10n.financeInvalidInterval;
                  },
                ),
                const SizedBox(height: 8),
                KeyedSubtree(
                  key: _dateFieldKey,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    shape: _dateError == null
                        ? null
                        : RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: const BorderSide(
                              color: BrainColors.validationError,
                              width: 1.6,
                            ),
                          ),
                    leading: const Icon(Icons.play_arrow_rounded),
                    title: Text(l10n.financeStartDate),
                    subtitle: Text(
                      DateFormat.yMMMd(l10n.localeName).format(_startDate),
                    ),
                    onTap: () async {
                      final picked = await _pickDate(_startDate);
                      if (picked != null) {
                        setState(() {
                          _startDate = picked;
                          _dateError = null;
                        });
                      }
                    },
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  shape: _dateError == null
                      ? null
                      : RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: const BorderSide(
                            color: BrainColors.validationError,
                            width: 1.6,
                          ),
                        ),
                  leading: const Icon(Icons.event_busy_outlined),
                  title: Text(l10n.financeEndDate),
                  subtitle: Text(
                    _endDate == null
                        ? l10n.financeNoEndDate
                        : DateFormat.yMMMd(l10n.localeName).format(_endDate!),
                  ),
                  trailing: _endDate == null
                      ? null
                      : IconButton(
                          tooltip: l10n.financeNoEndDate,
                          onPressed: () => setState(() {
                            _endDate = null;
                            _dateError = null;
                          }),
                          icon: const Icon(Icons.clear_rounded),
                        ),
                  onTap: () async {
                    final picked = await _pickDate(_endDate ?? _startDate);
                    if (picked != null) {
                      setState(() {
                        _endDate = picked;
                        _dateError = null;
                      });
                    }
                  },
                ),
                if (_dateError != null) ...[
                  const SizedBox(height: 4),
                  fieldErrorText(context, _dateError)!,
                ],
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _submit,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(
                    widget.existing == null
                        ? l10n.financeAdd
                        : l10n.financeSaveChanges,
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
