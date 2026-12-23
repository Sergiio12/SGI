// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../../config/design/app_colors.dart';
import '../../data/migrations/finance_category_migration.dart';
import '../shared/finance_category_ui.dart';
import '../shared/finance_form_field.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../models/finance_category_model.dart';
import '../../../../models/finance_transaction.dart';
import '../../../../providers/finance_provider.dart';
import '../../../../utils/notification_service_v2.dart';
import '../../../../widgets/color_spectrum_picker.dart';
import '../../../../widgets/field_error_text.dart';
import 'finance_dialog_common.dart';

class CategoryManagerDialog extends StatefulWidget {
  final FinanceProvider provider;

  const CategoryManagerDialog({super.key, required this.provider});

  @override
  State<CategoryManagerDialog> createState() => _CategoryManagerDialogState();
}

class _CategoryManagerDialogState extends State<CategoryManagerDialog> {
  late final TextEditingController _nameController;
  TransactionType _type = TransactionType.expense;
  int _selectedColor = 0xFFEF4444;
  String _selectedIcon = 'restaurant';
  String? _editingId;
  FinanceCategoryModel? _editingCategory;
  String? _nameError;
  final GlobalKey _nameFieldKey = GlobalKey();
  bool _lastDirty = false;

  bool get _hasUnsavedChanges =>
      _nameController.text.trim().isNotEmpty || _editingId != null;

  void _onFieldChanged() {
    final dirty = _hasUnsavedChanges;
    if (dirty || _lastDirty) {
      _lastDirty = dirty;
      if (_nameController.text.trim().isNotEmpty) _nameError = null;
      setState(() {});
    }
  }

  static const _colors = [
    0xFFEF4444,
    0xFFDC2626,
    0xFFB91C1C,
    0xFF991B1B,
    0xFFF97316,
    0xFFEA580C,
    0xFFD97706,
    0xFFF59E0B,
    0xFFEAB308,
    0xFFCA8A04,
    0xFF84CC16,
    0xFF65A30D,
    0xFF22C55E,
    0xFF16A34A,
    0xFF10B981,
    0xFF059669,
    0xFF14B8A6,
    0xFF0D9488,
    0xFF06B6D4,
    0xFF0891B2,
    0xFF3B82F6,
    0xFF2563EB,
    0xFF6366F1,
    0xFF4F46E5,
    0xFF8B5CF6,
    0xFF7C3AED,
    0xFFA855F7,
    0xFF9333EA,
    0xFFEC4899,
    0xFFDB2777,
    0xFFBE185D,
    0xFF9D174D,
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _nameController.addListener(_onFieldChanged);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _startEdit(FinanceCategoryModel cat) {
    setState(() {
      _editingId = cat.id;
      _editingCategory = cat;
      _nameController.text = cat.name;
      _type = cat.type;
      _selectedColor = cat.colorValue;
      _selectedIcon = cat.icon;
    });
  }

  void _cancelEdit() {
    setState(() {
      _editingId = null;
      _editingCategory = null;
      _nameController.clear();
    });
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = l10n.financeCategoryNameEmpty);
      revealValidationError(_nameFieldKey);
      return;
    }

    if (_editingId != null) {
      final existing = widget.provider.getCategoryByName(name);
      if (existing != null && existing.id != _editingId) {
        setState(() => _nameError = l10n.financeCategoryExists);
        revealValidationError(_nameFieldKey);
        return;
      }
      final previous =
          _editingCategory ??
          widget.provider.categoryById(_editingId) ??
          FinanceCategoryModel(
            id: _editingId!,
            name: name,
            type: _type,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          );
      final cat = previous.copyWith(
        name: name,
        type: _type,
        colorValue: _selectedColor,
        icon: _selectedIcon,
      );
      await widget.provider.updateCategory(cat);
      if (!mounted) return;
      _cancelEdit();
    } else {
      if (widget.provider.getCategoryByName(name) != null) {
        setState(() => _nameError = l10n.financeCategoryExists);
        revealValidationError(_nameFieldKey);
        return;
      }
      final saved = await widget.provider.addCategory(
        FinanceCategoryModel(
          id: const Uuid().v4(),
          name: name,
          type: _type,
          colorValue: _selectedColor,
          icon: _selectedIcon,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
      if (!saved || !mounted) return;
      _nameController.clear();
    }
    if (!mounted) return;
    _lastDirty = _hasUnsavedChanges;
    _nameError = null;
    setState(() {});
  }

  Future<bool> _onWillPop() async {
    if (!_hasUnsavedChanges) return true;
    return confirmDiscardChanges(context);
  }

  Future<void> _resolveIssue(UnresolvedCategoryReference issue) async {
    final provider = widget.provider;
    final candidates = provider.categories
        .where((category) => category.type == issue.type)
        .toList();
    final options = candidates.isEmpty ? provider.categories : candidates;
    final selected = await showDialog<FinanceCategoryModel>(
      context: context,
      builder: (dialogContext) {
        final colors = BrainColors.of(dialogContext);
        return AlertDialog(
          title: Text(
            AppLocalizations.of(dialogContext).financeResolveCategory,
          ),
          contentPadding: const EdgeInsets.fromLTRB(0, 12, 0, 8),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final category in options)
                  ListTile(
                    minVerticalPadding: 10,
                    leading: CircleAvatar(
                      backgroundColor: Color(
                        category.colorValue,
                      ).withValues(alpha: 0.16),
                      child: Icon(
                        FinanceCategoryUi.iconData(category.icon),
                        size: 18,
                        color: Color(category.colorValue),
                      ),
                    ),
                    title: Text(category.name),
                    subtitle: Text(
                      category.type == TransactionType.income
                          ? AppLocalizations.of(dialogContext).financeTypeIncome
                          : AppLocalizations.of(
                              dialogContext,
                            ).financeTypeExpense,
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textSecondary,
                      ),
                    ),
                    onTap: () => Navigator.pop(dialogContext, category),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(AppLocalizations.of(dialogContext).cancel),
            ),
          ],
        );
      },
    );
    if (selected == null || !mounted) return;
    final ok = await provider.resolveCategoryIssue(issue, selected);
    if (!mounted) return;
    if (ok) {
      setState(() {});
    } else {
      showErrorDialog(AppLocalizations.of(context).errorOccurred);
    }
  }

  String _issueKindLabel(AppLocalizations l10n, CategoryReferenceKind kind) =>
      switch (kind) {
        CategoryReferenceKind.transaction =>
          l10n.financeUnresolvedKindTransaction,
        CategoryReferenceKind.recurring => l10n.financeUnresolvedKindRecurring,
        CategoryReferenceKind.budgetLimit => l10n.financeUnresolvedKindBudget,
      };

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final issues = widget.provider.categoryIssues;
    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) Navigator.pop(context);
      },
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.9,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 12, 0),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 24,
                      decoration: BoxDecoration(
                        color: colors.accent,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _editingId != null
                            ? l10n.financeEditCategory
                            : l10n.financeManageCategories,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    if (_editingId != null)
                      TextButton(
                        onPressed: _cancelEdit,
                        child: Text(
                          l10n.cancel,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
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
              ),
              Flexible(
                child: Stack(
                  children: [
                    SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 92),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: ChoiceChip(
                                  label: Text(
                                    l10n.financeTypeExpense,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  selected: _type == TransactionType.expense,
                                  selectedColor: colors.red.withValues(
                                    alpha: 0.15,
                                  ),
                                  backgroundColor: colors.card,
                                  onSelected: _editingId != null
                                      ? null
                                      : (_) => setState(() {
                                          _type = TransactionType.expense;
                                          if (!FinanceCategoryModel.availableIcons
                                              .contains(_selectedIcon)) {
                                            _selectedIcon = 'restaurant';
                                          }
                                        }),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ChoiceChip(
                                  label: Text(
                                    l10n.financeTypeIncome,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  selected: _type == TransactionType.income,
                                  selectedColor: colors.green.withValues(
                                    alpha: 0.15,
                                  ),
                                  backgroundColor: colors.card,
                                  onSelected: _editingId != null
                                      ? null
                                      : (_) => setState(() {
                                          _type = TransactionType.income;
                                          if (!FinanceCategoryModel.availableIcons
                                              .contains(_selectedIcon)) {
                                            _selectedIcon = 'attach_money';
                                          }
                                        }),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          KeyedSubtree(
                            key: _nameFieldKey,
                            child: TextField(
                              selectAllOnFocus: false,
                              textInputAction: TextInputAction.done,
                              controller: _nameController,
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontSize: 14,
                              ),
                              decoration: financeInputDecoration(
                                context,
                                hintText: l10n.financeCategoryName,
                                errorText: _nameError,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            l10n.financeCategoryColor,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          SizedBox(
                            height: 48,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                for (final c in _colors)
                                  Semantics(
                                    button: true,
                                    selected: _selectedColor == c,
                                    label: l10n.financeCategoryColor,
                                    child: InkWell(
                                      customBorder: const CircleBorder(),
                                      onTap: () =>
                                          setState(() => _selectedColor = c),
                                      child: SizedBox(
                                        width: 44,
                                        height: 44,
                                        child: Center(
                                          child: Container(
                                            width: 30,
                                            height: 30,
                                            decoration: BoxDecoration(
                                              color: Color(c),
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: _selectedColor == c
                                                    ? colors.textPrimary
                                                    : Colors.transparent,
                                                width: 2,
                                              ),
                                            ),
                                            child: _selectedColor == c
                                                ? Icon(
                                                    Icons.check,
                                                    size: 16,
                                                    color:
                                                        BrainColors.readableOn(
                                                          Color(c),
                                                        ),
                                                  )
                                                : null,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                SpectrumSwatch(
                                  initialColor: Color(_selectedColor),
                                  size: 34,
                                  title: l10n.goalChooseColor,
                                  onChanged: (color) => setState(
                                    () => _selectedColor = color.toARGB32(),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l10n.financeCategoryIcon,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          SizedBox(
                            height: 48,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                for (final iconName
                                    in FinanceCategoryModel.availableIcons)
                                  Semantics(
                                    button: true,
                                    selected: _selectedIcon == iconName,
                                    label: l10n.financeCategoryIcon,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => setState(
                                        () => _selectedIcon = iconName,
                                      ),
                                      child: Container(
                                        width: 44,
                                        height: 44,
                                        margin: const EdgeInsets.only(right: 4),
                                        decoration: BoxDecoration(
                                          color: _selectedIcon == iconName
                                              ? Color(
                                                  _selectedColor,
                                                ).withValues(alpha: 0.18)
                                              : colors.surface,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: _selectedIcon == iconName
                                                ? Color(_selectedColor)
                                                : colors.hairline,
                                          ),
                                        ),
                                        child: Icon(
                                          FinanceCategoryUi.iconData(iconName),
                                          size: 20,
                                          color: _selectedIcon == iconName
                                              ? Color(_selectedColor)
                                              : colors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (issues.isNotEmpty) ...[
                            const SizedBox(height: 18),
                            Row(
                              children: [
                                Icon(
                                  Icons.warning_amber_rounded,
                                  size: 18,
                                  color: colors.orange,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    l10n.financeUnresolvedCategories,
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
                              l10n.financeUnresolvedCategoriesHint,
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.35,
                                color: colors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            for (final issue in issues)
                              Container(
                                margin: const EdgeInsets.only(bottom: 6),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: colors.card,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: colors.hairline),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${_issueKindLabel(l10n, issue.kind)} · ${issue.categoryName}',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: colors.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            issue.problem ==
                                                    CategoryReferenceProblem
                                                        .ambiguous
                                                ? l10n.financeUnresolvedReasonAmbiguous
                                                : l10n.financeUnresolvedReasonMissing,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: colors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () => _resolveIssue(issue),
                                      style: TextButton.styleFrom(
                                        minimumSize: const Size(44, 40),
                                      ),
                                      child: Text(l10n.financeResolveCategory),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                          if (_editingId == null) ...[
                            const SizedBox(height: 16),
                            for (final cat
                                in ([...widget.provider.categories]
                                  ..sort((a, b) {
                                    if (a.type == b.type) return 0;
                                    if (a.type == _type) return -1;
                                    if (b.type == _type) return 1;
                                    return 0;
                                  })))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.card,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: colors.border.withValues(
                                        alpha: 0.3,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 28,
                                        height: 28,
                                        decoration: BoxDecoration(
                                          color: Color(
                                            cat.colorValue,
                                          ).withValues(alpha: 0.16),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          FinanceCategoryUi.iconData(cat.icon),
                                          size: 15,
                                          color: Color(cat.colorValue),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          cat.name,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: colors.textPrimary,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color:
                                              (cat.type ==
                                                          TransactionType.income
                                                      ? colors.green
                                                      : colors.red)
                                                  .withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: Text(
                                          cat.type == TransactionType.income
                                              ? l10n.financeTypeIncome
                                              : l10n.financeTypeExpense,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: colors.textPrimary,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: l10n.edit,
                                        constraints: const BoxConstraints(
                                          minWidth: 44,
                                          minHeight: 44,
                                        ),
                                        onPressed: () => _startEdit(cat),
                                        icon: Icon(
                                          Icons.edit_outlined,
                                          size: 18,
                                          color: colors.accentText,
                                        ),
                                      ),
                                      if (widget.provider.categories.any(
                                        (c) =>
                                            c.type == cat.type &&
                                            c.id != cat.id,
                                      ))
                                        IconButton(
                                          tooltip: l10n.delete,
                                          constraints: const BoxConstraints(
                                            minWidth: 44,
                                            minHeight: 44,
                                          ),
                                          onPressed: () {
                                            showDialog<bool>(
                                              context: context,
                                              builder: (ctx) => AlertDialog(
                                                backgroundColor: colors.card,
                                                title: Text(
                                                  l10n.financeDeleteCategoryTitle,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    color: colors.textPrimary,
                                                  ),
                                                ),
                                                content: Text(
                                                  l10n.financeDeleteCategoryMsg(
                                                    cat.name,
                                                  ),
                                                  style: TextStyle(
                                                    color: colors.textSecondary,
                                                  ),
                                                ),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                          ctx,
                                                          false,
                                                        ),
                                                    child: Text(
                                                      l10n.cancel,
                                                      style: TextStyle(
                                                        color: colors
                                                            .textSecondary,
                                                      ),
                                                    ),
                                                  ),
                                                  FilledButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                          ctx,
                                                          true,
                                                        ),
                                                    style: FilledButton.styleFrom(
                                                      backgroundColor:
                                                          colors.red,
                                                      foregroundColor:
                                                          BrainColors.readableOn(
                                                            colors.red,
                                                          ),
                                                    ),
                                                    child: Text(l10n.delete),
                                                  ),
                                                ],
                                              ),
                                            ).then((confirmed) async {
                                              if (confirmed != true ||
                                                  !mounted) {
                                                return;
                                              }
                                              final deleted = await widget
                                                  .provider
                                                  .deleteCategory(cat.id);
                                              if (!deleted || !mounted) return;
                                              showSuccessNotification(
                                                l10n.financeCategoryDeleted,
                                                actionLabel: l10n.financeUndo,
                                                onAction: () {
                                                  unawaited(
                                                    widget.provider
                                                        .restoreCategory(cat),
                                                  );
                                                },
                                              );
                                              setState(() {});
                                            });
                                          },
                                          icon: Icon(
                                            Icons.delete_outline,
                                            size: 18,
                                            color: colors.red,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                    Positioned(
                      right: 20,
                      bottom: 20,
                      child: FloatingActionButton.extended(
                        heroTag: 'finance-category-save',
                        onPressed: _save,
                        backgroundColor: colors.accent,
                        foregroundColor: colors.onAccent,
                        icon: Icon(
                          _editingId != null ? Icons.save : Icons.add,
                          size: 18,
                        ),
                        label: Text(
                          _editingId != null
                              ? l10n.financeSaveChanges
                              : l10n.financeAddCategory,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
