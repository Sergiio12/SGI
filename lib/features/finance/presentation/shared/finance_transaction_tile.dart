// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../config/design/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../models/finance_transaction.dart';
import 'finance_surface.dart';
import 'money_text.dart';

enum FinanceTransactionAction {
  view,
  edit,
  analyze,
  duplicate,
  sharePdf,
  toggleFavorite,
  editTags,
  delete,
}

/// Shared transaction row: concept, category, date, sign and amount are always
/// visible in the row itself; secondary actions live in an accessible menu.
class FinanceTransactionTile extends StatelessWidget {
  final FinanceTransaction transaction;
  final String currencySymbol;
  final Color categoryColor;
  final IconData categoryIcon;
  final bool selectionMode;
  final bool selected;
  final ValueChanged<bool>? onSelect;
  final VoidCallback? onLongPress;
  final VoidCallback? onTap;
  final VoidCallback? onView;
  final VoidCallback? onEdit;
  final VoidCallback? onAnalyze;
  final VoidCallback? onDuplicate;
  final VoidCallback? onSharePdf;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onEditTags;
  final VoidCallback? onDelete;
  final bool showMenu;

  const FinanceTransactionTile({
    super.key,
    required this.transaction,
    required this.currencySymbol,
    required this.categoryColor,
    required this.categoryIcon,
    this.selectionMode = false,
    this.selected = false,
    this.onSelect,
    this.onLongPress,
    this.onTap,
    this.onView,
    this.onEdit,
    this.onAnalyze,
    this.onDuplicate,
    this.onSharePdf,
    this.onToggleFavorite,
    this.onEditTags,
    this.onDelete,
    this.showMenu = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final isIncome = transaction.type == TransactionType.income;
    final amountColor = colors.readableText(
      isIncome ? colors.green : colors.red,
    );
    final dateStr = DateFormat.MMMd(l10n.localeName).format(transaction.date);
    final title = transaction.description.trim().isNotEmpty
        ? transaction.description.trim()
        : transaction.category;
    final hasMenu =
        showMenu &&
        !selectionMode &&
        (onView != null ||
            onEdit != null ||
            onAnalyze != null ||
            onDuplicate != null ||
            onSharePdf != null ||
            onToggleFavorite != null ||
            onEditTags != null ||
            onDelete != null);

    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: categoryColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(categoryIcon, size: 19, color: categoryColor),
            ),
            if (selectionMode)
              Positioned(
                right: -4,
                bottom: -4,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: selected ? colors.accent : colors.card,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? colors.accent : colors.border,
                      width: 1.5,
                    ),
                  ),
                  child: selected
                      ? Icon(Icons.check, size: 13, color: colors.onAccent)
                      : null,
                ),
              ),
          ],
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                softWrap: true,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    transaction.category,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: colors.textSecondary,
                    ),
                  ),
                  Text(
                    '·',
                    style: TextStyle(fontSize: 12, color: colors.textTertiary),
                  ),
                  Text(
                    dateStr,
                    style: TextStyle(fontSize: 12, color: colors.textTertiary),
                  ),
                  if (transaction.isFavorite)
                    Semantics(
                      label: l10n.favorites,
                      child: Icon(
                        Icons.favorite_rounded,
                        size: 13,
                        color: colors.pink,
                      ),
                    ),
                ],
              ),
              if (transaction.tags.isNotEmpty) ...[
                const SizedBox(height: 5),
                Wrap(
                  spacing: 5,
                  runSpacing: 4,
                  children: [
                    for (final tag in transaction.tags)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surfaceVariant,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '#$tag',
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
            MoneyText(
              isIncome ? transaction.amount : -transaction.amount,
              currencySymbol: currencySymbol,
              signed: true,
              maxLines: 1,
              softWrap: false,
              semanticsLabel:
                  '${isIncome ? l10n.financeIncome : l10n.financeExpense}: '
                  '${transaction.description.isNotEmpty ? transaction.description : transaction.category}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: amountColor,
              ),
            ),
            if (hasMenu)
              PopupMenuButton<FinanceTransactionAction>(
                key: ValueKey('tx-menu-${transaction.id}'),
                tooltip: l10n.moreOptions,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 20,
                  color: colors.textTertiary,
                ),
                onSelected: (action) {
                  switch (action) {
                    case FinanceTransactionAction.view:
                      onView?.call();
                      break;
                    case FinanceTransactionAction.edit:
                      onEdit?.call();
                      break;
                    case FinanceTransactionAction.analyze:
                      onAnalyze?.call();
                      break;
                    case FinanceTransactionAction.duplicate:
                      onDuplicate?.call();
                      break;
                    case FinanceTransactionAction.sharePdf:
                      onSharePdf?.call();
                      break;
                    case FinanceTransactionAction.toggleFavorite:
                      onToggleFavorite?.call();
                      break;
                    case FinanceTransactionAction.editTags:
                      onEditTags?.call();
                      break;
                    case FinanceTransactionAction.delete:
                      onDelete?.call();
                      break;
                  }
                },
                itemBuilder: (context) => [
                  if (onView != null)
                    PopupMenuItem(
                      value: FinanceTransactionAction.view,
                      child: _menuRow(
                        Icons.visibility_outlined,
                        l10n.financeTransactionDetails,
                        colors,
                      ),
                    ),
                  if (onEdit != null)
                    PopupMenuItem(
                      value: FinanceTransactionAction.edit,
                      child: _menuRow(Icons.edit_outlined, l10n.edit, colors),
                    ),
                  if (onAnalyze != null)
                    PopupMenuItem(
                      value: FinanceTransactionAction.analyze,
                      child: _menuRow(
                        Icons.pie_chart_outline_rounded,
                        l10n.financeAnalyze,
                        colors,
                      ),
                    ),
                  if (onDuplicate != null)
                    PopupMenuItem(
                      value: FinanceTransactionAction.duplicate,
                      child: _menuRow(
                        Icons.copy_outlined,
                        l10n.duplicate,
                        colors,
                      ),
                    ),
                  if (onSharePdf != null)
                    PopupMenuItem(
                      value: FinanceTransactionAction.sharePdf,
                      child: _menuRow(
                        Icons.picture_as_pdf_outlined,
                        l10n.sharePdf,
                        colors,
                      ),
                    ),
                  if (onToggleFavorite != null)
                    PopupMenuItem(
                      value: FinanceTransactionAction.toggleFavorite,
                      child: _menuRow(
                        transaction.isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        transaction.isFavorite
                            ? l10n.removeFromFavorites
                            : l10n.addToFavorites,
                        colors,
                      ),
                    ),
                  if (onEditTags != null)
                    PopupMenuItem(
                      value: FinanceTransactionAction.editTags,
                      child: _menuRow(
                        Icons.sell_outlined,
                        l10n.financeEditTags,
                        colors,
                      ),
                    ),
                  if (onDelete != null) ...[
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      value: FinanceTransactionAction.delete,
                      child: _menuRow(
                        Icons.delete_outline_rounded,
                        l10n.delete,
                        colors,
                        color: colors.red,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FinanceSurface(
        padding: const EdgeInsets.fromLTRB(12, 12, 8, 10),
        color: selected ? colors.accent.withValues(alpha: 0.06) : null,
        borderColor: selected ? colors.accent : null,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onLongPress: onLongPress,
            onTap: selectionMode ? () => onSelect?.call(!selected) : onTap,
            child: content,
          ),
        ),
      ),
    );
  }

  Widget _menuRow(
    IconData icon,
    String label,
    BrainColors colors, {
    Color? color,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color ?? colors.textSecondary),
        const SizedBox(width: 10),
        Flexible(child: Text(label)),
      ],
    );
  }
}
