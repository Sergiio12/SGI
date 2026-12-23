// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';

class PaginationControls extends StatelessWidget {
  final int currentPage;
  final int totalPages;
  final int totalItems;
  final int pageSize;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<int> onPageSizeChanged;

  /// Outer spacing; a list that already has horizontal padding passes zero so
  /// the range and page buttons line up with the cards above them.
  final EdgeInsetsGeometry padding;

  static const List<int> pageSizeOptions = [5, 10, 15, 20];

  const PaginationControls({
    super.key,
    required this.currentPage,
    required this.totalPages,
    required this.totalItems,
    required this.pageSize,
    required this.onPageChanged,
    required this.onPageSizeChanged,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 12),
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Shown as soon as there is more than one item, even when they all fit on
    // the first page: the user asked for the pager to be always visible.
    if (totalItems <= 1) return const SizedBox.shrink();

    final colors = BrainColors.of(context);
    final start = currentPage * pageSize + 1;
    final end = ((currentPage + 1) * pageSize).clamp(0, totalItems);

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: colors.border.withValues(alpha: 0.3)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The range and the page-size control wrap onto two lines instead of
          // overflowing a 320 dp screen or a large text scale.
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 6,
            children: [
              Text(
                l10n.paginationRange(start, end, totalItems),
                style: TextStyle(
                  fontSize: 11,
                  color: colors.textTertiary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Tooltip(
                message: l10n.paginationItemsPerPage,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _showPageSizePicker(context),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 30),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: colors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$pageSize',
                            style: TextStyle(
                              fontSize: 11,
                              color: colors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.unfold_more,
                            size: 12,
                            color: colors.textTertiary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _PageNavBtn(
                icon: Icons.chevron_left,
                tooltip: l10n.previousPage,
                onTap: currentPage > 0
                    ? () => onPageChanged(currentPage - 1)
                    : null,
              ),
              const SizedBox(width: 4),
              ..._visiblePages.map(
                (p) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: _PageDot(
                    label: p == -1 ? '\u2026' : '${p + 1}',
                    isCurrent: p == currentPage,
                    onTap: p == -1 ? null : () => onPageChanged(p),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              _PageNavBtn(
                icon: Icons.chevron_right,
                tooltip: l10n.nextPage,
                onTap: currentPage < totalPages - 1
                    ? () => onPageChanged(currentPage + 1)
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<int> get _visiblePages {
    if (totalPages <= 5) return List.generate(totalPages, (i) => i);
    final pages = <int>[];
    pages.add(0);
    final start = (currentPage - 1).clamp(1, totalPages - 4);
    final end = (currentPage + 1).clamp(2, totalPages - 2);
    if (start > 1) pages.add(-1);
    for (int i = start; i <= end; i++) {
      pages.add(i);
    }
    if (end < totalPages - 2) pages.add(-1);
    if (totalPages > 1) pages.add(totalPages - 1);
    return pages;
  }

  void _showPageSizePicker(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: colors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.paginationItemsPerPage,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              ...PaginationControls.pageSizeOptions.map((size) {
                final selected = size == pageSize;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: GestureDetector(
                    onTap: () {
                      onPageSizeChanged(size);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? colors.accent.withValues(alpha: 0.1)
                            : colors.card.withValues(alpha: 0),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected
                              ? colors.accent.withValues(alpha: 0.3)
                              : colors.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '$size',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: selected
                                    ? colors.accent
                                    : colors.textPrimary,
                              ),
                            ),
                          ),
                          if (selected)
                            Icon(Icons.check, size: 18, color: colors.accent),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageNavBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  const _PageNavBtn({required this.icon, required this.tooltip, this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: onTap != null
                  ? colors.surface
                  : colors.card.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: onTap != null ? colors.border : Colors.transparent,
              ),
            ),
            child: Icon(
              icon,
              size: 16,
              color: onTap != null
                  ? colors.textSecondary
                  : colors.textTertiary.withValues(alpha: 0.2),
            ),
          ),
        ),
      ),
    );
  }
}

class _PageDot extends StatelessWidget {
  final String label;
  final bool isCurrent;
  final VoidCallback? onTap;

  const _PageDot({
    required this.label,
    required this.isCurrent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isCurrent
                ? colors.accent.withValues(alpha: 0.15)
                : colors.card.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(6),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: label == '\u2026'
                ? Text(
                    label,
                    style: TextStyle(fontSize: 12, color: colors.textTertiary),
                  )
                : Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                      color: isCurrent
                          ? colors.accentText
                          : colors.textSecondary,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
