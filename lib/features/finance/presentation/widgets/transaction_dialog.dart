// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../config/design/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../models/finance_category_model.dart';
import '../../../../models/finance_transaction.dart';
import '../../../../providers/finance_provider.dart';
import '../../../../providers/settings_provider.dart';
import '../../../../utils/format_prefs.dart';
import '../shared/finance_category_ui.dart';
import '../shared/finance_form_field.dart';
import '../../../../widgets/field_error_text.dart';
import 'category_manager_dialog.dart';
import 'finance_dialog_common.dart';
import '../../../../utils/app_pickers.dart';

class TransactionDialog extends StatefulWidget {
  final FinanceProvider provider;
  final FinanceTransaction? transaction;

  /// Source values for an editable duplicate draft: saving always creates a
  /// new transaction instead of writing a silent copy.
  final FinanceTransaction? duplicateOf;

  /// Opening an existing transaction shows its details first; editing is an
  /// explicit action. The context menu can skip straight to the form.
  final bool startInEditMode;

  /// Focus the tags field when the menu action "Etiquetas" opens the form.
  final bool focusTags;

  const TransactionDialog({
    super.key,
    required this.provider,
    this.transaction,
    this.duplicateOf,
    this.startInEditMode = false,
    this.focusTags = false,
  });

  @override
  State<TransactionDialog> createState() => _TransactionDialogState();
}

class _TxFormSnapshot {
  final String amount;
  final String desc;
  final String notes;
  final String tags;
  final bool favorite;
  final TransactionType type;
  final String category;
  final DateTime date;

  const _TxFormSnapshot({
    required this.amount,
    required this.desc,
    required this.notes,
    required this.tags,
    required this.favorite,
    required this.type,
    required this.category,
    required this.date,
  });

  @override
  bool operator ==(Object other) =>
      other is _TxFormSnapshot &&
      other.amount == amount &&
      other.desc == desc &&
      other.notes == notes &&
      other.tags == tags &&
      other.favorite == favorite &&
      other.type == type &&
      other.category == category &&
      other.date == date;

  @override
  int get hashCode =>
      Object.hash(amount, desc, notes, tags, favorite, type, category, date);
}

class _TransactionDialogState extends State<TransactionDialog> {
  late final TextEditingController _amountController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _notesController;
  late final TextEditingController _tagsController;
  final FocusNode _tagsFocus = FocusNode();
  late TransactionType _selectedType;
  late String _selectedCategory;
  String? _selectedCategoryId;
  late DateTime _selectedDate;
  late bool _favorite;
  _TxFormSnapshot? _initialSnapshot;
  bool _lastDirty = false;
  bool _lastCanSave = false;
  late bool _isEditing;
  String? _amountError;
  String? _categoryError;
  final GlobalKey _amountFieldKey = GlobalKey();
  final GlobalKey _categoryFieldKey = GlobalKey();

  InputDecoration _smallFieldDecoration({
    required String hintText,
    required IconData icon,
  }) => financeInputDecoration(
    context,
    hintText: hintText,
    prefixIcon: icon,
    focusedColor: _selectedType == TransactionType.expense
        ? BrainColors.of(context).red
        : BrainColors.of(context).green,
  );

  bool get _canSave {
    final amount = FormatPrefs.parseMoney(_amountController.text);
    return amount != null && amount > 0;
  }

  List<String> get _tags => _tagsController.text
      .split(',')
      .map((tag) => tag.trim())
      .where((tag) => tag.isNotEmpty)
      .toSet()
      .toList();

  _TxFormSnapshot get _currentSnapshot => _TxFormSnapshot(
    amount: _amountController.text,
    desc: _descriptionController.text,
    notes: _notesController.text,
    tags: _tagsController.text,
    favorite: _favorite,
    type: _selectedType,
    category: _selectedCategory,
    date: _selectedDate,
  );

  bool get _hasUnsavedChanges =>
      _initialSnapshot != null && _currentSnapshot != _initialSnapshot;

  void _onFieldChanged() {
    final dirty = _hasUnsavedChanges;
    final canSave = _canSave;
    // Rebuild on every keystroke while dirty: _lastDirty can go stale when a
    // non-text control reverts the form to clean without any typing.
    if (dirty || _lastDirty || canSave != _lastCanSave) {
      _lastDirty = dirty;
      _lastCanSave = canSave;
      if (canSave) _amountError = null;
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    final t = widget.transaction ?? widget.duplicateOf;
    _isEditing =
        widget.transaction == null ||
        widget.startInEditMode ||
        widget.duplicateOf != null;
    _amountController = TextEditingController(
      text: t != null ? t.amount.toString() : '',
    );
    _descriptionController = TextEditingController(
      text: t != null ? t.description : '',
    );
    _notesController = TextEditingController(text: t != null ? t.notes : '');
    _tagsController = TextEditingController(
      text: t != null ? t.tags.join(', ') : '',
    );
    _selectedType = t != null ? t.type : TransactionType.expense;
    _favorite = t?.isFavorite ?? false;
    _selectedDate = t != null ? t.date : DateTime.now();
    if (t != null) {
      final categories = widget.provider.categories
          .where((category) => category.type == _selectedType)
          .toList();
      final idMatches = t.categoryId != null
          ? categories.where((c) => c.id == t.categoryId).toList()
          : const <FinanceCategoryModel>[];
      final nameMatches = categories
          .where((c) => c.name == t.category)
          .toList();
      final matched = idMatches.isNotEmpty
          ? idMatches.first
          : (nameMatches.length == 1 ? nameMatches.single : null);
      _selectedCategory = matched?.name ?? t.category;
      _selectedCategoryId = matched?.id ?? t.categoryId;
    } else {
      final fallback = _fallbackCategory(TransactionType.expense);
      _selectedCategory = fallback?.name ?? '';
      _selectedCategoryId = fallback?.id;
    }
    for (final c in [
      _amountController,
      _descriptionController,
      _notesController,
      _tagsController,
    ]) {
      c.addListener(_onFieldChanged);
    }
    _initialSnapshot = _currentSnapshot;
    if (widget.focusTags) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _tagsFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    _notesController.dispose();
    _tagsController.dispose();
    _tagsFocus.dispose();
    super.dispose();
  }

  FinanceCategoryModel? _fallbackCategory(TransactionType type) {
    final categories = widget.provider.categories
        .where((category) => category.type == type)
        .toList();
    final defaultId = type == TransactionType.expense
        ? 'cat_expense_other'
        : 'cat_income_salary';
    final localizedId = widget.provider.categoryById(defaultId);
    if (localizedId != null) return localizedId;
    return categories.isNotEmpty ? categories.first : null;
  }

  /// Switching the type keeps the chosen category when it also exists for the
  /// new type; otherwise it falls back to one of that type.
  void _selectType(TransactionType type) {
    if (type == _selectedType) return;
    final categories = widget.provider.categories
        .where((category) => category.type == type)
        .toList();
    FinanceCategoryModel? matched;
    if (_selectedCategoryId != null) {
      for (final category in categories) {
        if (category.id == _selectedCategoryId) matched = category;
      }
    }
    if (matched == null) {
      final byName = categories
          .where((category) => category.name == _selectedCategory)
          .toList();
      if (byName.length == 1) matched = byName.single;
    }
    final fallback = _fallbackCategory(type);
    setState(() {
      _selectedType = type;
      _categoryError = null;
      _selectedCategory = matched?.name ?? fallback?.name ?? _selectedCategory;
      _selectedCategoryId = matched?.id ?? fallback?.id;
    });
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final amount = FormatPrefs.parseMoney(_amountController.text);
    if (amount == null || amount <= 0) {
      setState(() => _amountError = l10n.financeInvalidAmount);
      revealValidationError(_amountFieldKey);
      return;
    }
    if (_selectedCategory.isEmpty) {
      setState(() => _categoryError = l10n.financeSelectCategory);
      revealValidationError(_categoryFieldKey);
      return;
    }
    setState(() {
      _amountError = null;
      _categoryError = null;
    });
    final navigator = Navigator.of(context);

    // A new transaction is always in edit mode, but it has nothing to update:
    // selecting the branch by _isEditing dereferenced a null transaction.
    final result = widget.transaction != null
        ? await widget.provider.updateTransaction(
            widget.transaction!.copyWith(
              amount: amount,
              type: _selectedType,
              category: _selectedCategory,
              categoryId: _selectedCategoryId,
              description: _descriptionController.text.trim(),
              date: _selectedDate,
              notes: _notesController.text.trim(),
              tags: _tags,
              isFavorite: _favorite,
            ),
          )
        : await widget.provider.addTransaction(
            amount: amount,
            type: _selectedType,
            category: _selectedCategory,
            categoryId: _selectedCategoryId,
            description: _descriptionController.text.trim(),
            date: _selectedDate,
            notes: _notesController.text.trim(),
            tags: _tags,
            isFavorite: _favorite,
          );
    if (!result.isSuccess) return;
    if (context.mounted) {
      _initialSnapshot = _currentSnapshot;
      navigator.pop();
    }
  }

  Future<bool> _onWillPop() async {
    if (!_hasUnsavedChanges) return true;
    return confirmDiscardChanges(context);
  }

  Widget _buildDetails(BrainColors colors, String currencySymbol) {
    final transaction = widget.transaction!;
    final l10n = AppLocalizations.of(context);
    final isIncome = transaction.type == TransactionType.income;
    final color = isIncome ? colors.green : colors.red;
    final locale = l10n.localeName;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    isIncome
                        ? Icons.arrow_downward_rounded
                        : Icons.arrow_upward_rounded,
                    size: 16,
                    color: color,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isIncome ? l10n.financeTypeIncome : l10n.financeTypeExpense,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '${isIncome ? '+' : '−'}'
                  '${FormatPrefs.formatMoney(transaction.amount, symbol: currencySymbol)}',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (transaction.description.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            transaction.description,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
        ],
        const SizedBox(height: 14),
        _detailRow(
          Icons.category_outlined,
          l10n.financeCategory,
          transaction.category,
          colors,
        ),
        _detailRow(
          Icons.calendar_today_rounded,
          l10n.dateLabel,
          DateFormat.yMMMd(locale).format(transaction.date),
          colors,
        ),
        if (transaction.notes.isNotEmpty)
          _detailRow(
            Icons.notes_rounded,
            l10n.notes,
            transaction.notes,
            colors,
          ),
        if (transaction.tags.isNotEmpty)
          _detailRow(
            Icons.sell_outlined,
            l10n.tags,
            transaction.tags.join(', '),
            colors,
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                _favorite ? l10n.favorites : l10n.financeFavoriteHint,
                style: TextStyle(fontSize: 12, color: colors.textSecondary),
              ),
            ),
            IconButton(
              tooltip: _favorite
                  ? l10n.removeFromFavorites
                  : l10n.addToFavorites,
              onPressed: () async {
                await widget.provider.toggleFavorite(transaction.id);
                if (!mounted) return;
                setState(() => _favorite = !_favorite);
              },
              icon: Icon(
                _favorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: _favorite ? colors.pink : colors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () => setState(() => _isEditing = true),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: Text(l10n.edit),
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent,
              foregroundColor: colors.onAccent,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _detailRow(
    IconData icon,
    String label,
    String value,
    BrainColors colors,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: colors.textTertiary),
          const SizedBox(width: 10),
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: colors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final currencySymbol = context.select<SettingsProvider, String>(
      (settings) => settings.currencySymbol,
    );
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
                      color: _selectedType == TransactionType.expense
                          ? colors.red
                          : colors.green,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      _isEditing
                          ? widget.duplicateOf != null
                                ? AppLocalizations.of(
                                    context,
                                  ).financeDuplicateTransaction
                                : widget.transaction != null
                                ? AppLocalizations.of(
                                    context,
                                  ).financeEditTransaction
                                : AppLocalizations.of(
                                    context,
                                  ).financeNewTransaction
                          : AppLocalizations.of(
                              context,
                            ).financeTransactionDetails,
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
              if (!_isEditing) ...[
                const SizedBox(height: 20),
                _buildDetails(colors, currencySymbol),
              ] else ...[
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.arrow_upward_rounded,
                              size: 14,
                              color: _selectedType == TransactionType.expense
                                  ? colors.red
                                  : colors.textTertiary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              AppLocalizations.of(context).financeTypeExpense,
                              style: TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                        selected: _selectedType == TransactionType.expense,
                        selectedColor: colors.red.withValues(alpha: 0.15),
                        backgroundColor: colors.card,
                        labelStyle: TextStyle(
                          color: _selectedType == TransactionType.expense
                              ? colors.textPrimary
                              : colors.textSecondary,
                          fontWeight: _selectedType == TransactionType.expense
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                        side: BorderSide(
                          color: _selectedType == TransactionType.expense
                              ? colors.red.withValues(alpha: 0.4)
                              : colors.border,
                        ),
                        onSelected: (_) => _selectType(TransactionType.expense),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.arrow_downward_rounded,
                              size: 14,
                              color: _selectedType == TransactionType.income
                                  ? colors.green
                                  : colors.textTertiary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              AppLocalizations.of(context).financeTypeIncome,
                              style: TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                        selected: _selectedType == TransactionType.income,
                        selectedColor: colors.green.withValues(alpha: 0.15),
                        backgroundColor: colors.card,
                        labelStyle: TextStyle(
                          color: _selectedType == TransactionType.income
                              ? colors.textPrimary
                              : colors.textSecondary,
                          fontWeight: _selectedType == TransactionType.income
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                        side: BorderSide(
                          color: _selectedType == TransactionType.income
                              ? colors.green.withValues(alpha: 0.4)
                              : colors.border,
                        ),
                        onSelected: (_) => _selectType(TransactionType.income),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                KeyedSubtree(
                  key: _amountFieldKey,
                  child: TextField(
                    selectAllOnFocus: false,
                    textInputAction: TextInputAction.next,
                    controller: _amountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration:
                        financeInputDecoration(
                          context,
                          hintText: '0.00',
                          prefixText: '$currencySymbol ',
                          focusedColor: _selectedType == TransactionType.expense
                              ? colors.red
                              : colors.green,
                          errorText: _amountError,
                        ).copyWith(
                          hintStyle: TextStyle(
                            color: colors.textTertiary,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                          prefixStyle: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 18,
                          ),
                        ),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  selectAllOnFocus: false,
                  textInputAction: TextInputAction.next,
                  controller: _descriptionController,
                  maxLength: 40,
                  maxLengthEnforcement: MaxLengthEnforcement.enforced,
                  style: TextStyle(color: colors.textPrimary, fontSize: 14),
                  decoration: _smallFieldDecoration(
                    hintText: AppLocalizations.of(context).description,
                    icon: Icons.description_outlined,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  AppLocalizations.of(context).financeCategory,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                KeyedSubtree(
                  key: _categoryFieldKey,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ...context
                          .read<FinanceProvider>()
                          .categories
                          .where((c) => c.type == _selectedType)
                          .map((cat) {
                            final isSelected =
                                _selectedCategoryId == cat.id ||
                                (_selectedCategoryId == null &&
                                    _selectedCategory == cat.name);
                            return ChoiceChip(
                              avatar: Icon(
                                FinanceCategoryUi.iconData(cat.icon),
                                size: 16,
                                color: Color(cat.colorValue),
                              ),
                              label: Text(
                                cat.name,
                                style: TextStyle(fontSize: 12),
                              ),
                              selected: isSelected,
                              selectedColor:
                                  (_selectedType == TransactionType.expense
                                          ? colors.red
                                          : colors.green)
                                      .withValues(alpha: 0.15),
                              backgroundColor: colors.card,
                              labelStyle: TextStyle(
                                color: isSelected
                                    ? colors.textPrimary
                                    : colors.textSecondary,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                              side: BorderSide(
                                color: isSelected
                                    ? (_selectedType == TransactionType.expense
                                              ? colors.red
                                              : colors.green)
                                          .withValues(alpha: 0.4)
                                    : colors.border,
                              ),
                              onSelected: (_) => setState(() {
                                _selectedCategory = cat.name;
                                _selectedCategoryId = cat.id;
                                _categoryError = null;
                              }),
                            );
                          }),
                      GestureDetector(
                        onTap: () async {
                          final selectedId = _selectedCategoryId;
                          await showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            useSafeArea: true,
                            backgroundColor: colors.surface,
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(24),
                              ),
                            ),
                            builder: (ctx) => CategoryManagerDialog(
                              provider: widget.provider,
                            ),
                          );
                          if (!mounted) return;
                          final categories = widget.provider.categories
                              .where((c) => c.type == _selectedType)
                              .toList();
                          FinanceCategoryModel? matched;
                          for (final category in categories) {
                            if (category.id == selectedId) {
                              matched = category;
                              break;
                            }
                          }
                          if (matched == null) {
                            final byName = categories
                                .where((c) => c.name == _selectedCategory)
                                .toList();
                            if (byName.length == 1) matched = byName.single;
                          }
                          setState(() {
                            if (matched != null) {
                              _selectedCategory = matched.name;
                              _selectedCategoryId = matched.id;
                            } else if (categories.isNotEmpty) {
                              _selectedCategory = categories.first.name;
                              _selectedCategoryId = categories.first.id;
                            }
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: colors.card,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: colors.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.settings_rounded,
                                size: 12,
                                color: colors.textTertiary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                AppLocalizations.of(context).manageSection,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: colors.textTertiary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_categoryError != null) ...[
                  const SizedBox(height: 6),
                  fieldErrorText(context, _categoryError)!,
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(
                      Icons.calendar_today_rounded,
                      size: 16,
                      color: colors.textTertiary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        onTap: () async {
                          final picked = await showAppDateTimePicker(
                            context: context,
                            initialDate: _selectedDate,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100),
                            builder: (context, child) {
                              return Theme(
                                data: Theme.of(context).copyWith(
                                  datePickerTheme: DatePickerThemeData(
                                    backgroundColor: colors.card,
                                    headerBackgroundColor:
                                        _selectedType == TransactionType.expense
                                        ? colors.red
                                        : colors.green,
                                    headerForegroundColor:
                                        BrainColors.readableOn(
                                          _selectedType ==
                                                  TransactionType.expense
                                              ? colors.red
                                              : colors.green,
                                        ),
                                    dayForegroundColor:
                                        WidgetStateProperty.resolveWith((
                                          states,
                                        ) {
                                          if (states.contains(
                                            WidgetState.selected,
                                          )) {
                                            return BrainColors.readableOn(
                                              _selectedType ==
                                                      TransactionType.expense
                                                  ? colors.red
                                                  : colors.green,
                                            );
                                          }
                                          return colors.textPrimary;
                                        }),
                                    dayBackgroundColor:
                                        WidgetStateProperty.resolveWith((
                                          states,
                                        ) {
                                          if (states.contains(
                                            WidgetState.selected,
                                          )) {
                                            return _selectedType ==
                                                    TransactionType.expense
                                                ? colors.red
                                                : colors.green;
                                          }
                                          return Colors.transparent;
                                        }),
                                  ),
                                ),
                                child: child!,
                              );
                            },
                          );
                          if (picked != null) {
                            setState(() => _selectedDate = picked);
                          }
                        },
                        child: Text(
                          DateFormat.yMMMd(
                            AppLocalizations.of(context).localeName,
                          ).format(_selectedDate),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _save,
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            _selectedType == TransactionType.expense
                            ? colors.red
                            : colors.green,
                        foregroundColor: BrainColors.readableOn(
                          _selectedType == TransactionType.expense
                              ? colors.red
                              : colors.green,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                      ),
                      child: Text(
                        widget.transaction != null
                            ? AppLocalizations.of(context).financeUpdate
                            : AppLocalizations.of(context).financeAdd,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  selectAllOnFocus: false,
                  controller: _notesController,
                  maxLines: 2,
                  style: TextStyle(color: colors.textPrimary, fontSize: 13),
                  decoration: _smallFieldDecoration(
                    hintText: AppLocalizations.of(context).financeNotesOptional,
                    icon: Icons.notes_rounded,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  selectAllOnFocus: false,
                  controller: _tagsController,
                  focusNode: _tagsFocus,
                  maxLines: 2,
                  style: TextStyle(color: colors.textPrimary, fontSize: 13),
                  decoration: _smallFieldDecoration(
                    hintText: AppLocalizations.of(
                      context,
                    ).financeTagsEditorLabel,
                    icon: Icons.sell_outlined,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppLocalizations.of(context).financeTagsHint,
                  style: TextStyle(fontSize: 12, color: colors.textTertiary),
                ),
                const SizedBox(height: 6),
                Semantics(
                  label: AppLocalizations.of(context).favorites,
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: _favorite,
                    onChanged: (value) {
                      setState(() => _favorite = value);
                      _onFieldChanged();
                    },
                    activeThumbColor: colors.accent,
                    title: Text(
                      AppLocalizations.of(context).favorites,
                      style: TextStyle(fontSize: 13, color: colors.textPrimary),
                    ),
                    secondary: Icon(
                      _favorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: _favorite ? colors.pink : colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
