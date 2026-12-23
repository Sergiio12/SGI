// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../../../config/design/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import 'finance_surface.dart';

/// Wraps a financial chart with a visible textual summary, semantic label and
/// an optional tabular alternative for screen readers and small screens.
class FinanceChartFrame extends StatefulWidget {
  final String title;
  final String? subtitle;
  final String semanticSummary;
  final Widget child;
  final List<String> tableColumns;
  final List<List<String>> tableRows;
  final Widget? trailing;

  const FinanceChartFrame({
    super.key,
    required this.title,
    this.subtitle,
    required this.semanticSummary,
    required this.child,
    this.tableColumns = const [],
    this.tableRows = const [],
    this.trailing,
  });

  @override
  State<FinanceChartFrame> createState() => _FinanceChartFrameState();
}

class _FinanceChartFrameState extends State<FinanceChartFrame> {
  bool _showTable = false;

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final hasTable =
        widget.tableColumns.isNotEmpty && widget.tableRows.isNotEmpty;
    return FinanceSurface(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    if (widget.subtitle != null &&
                        widget.subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        widget.subtitle!,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.3,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (widget.trailing != null) widget.trailing!,
              if (hasTable)
                TextButton(
                  onPressed: () => setState(() => _showTable = !_showTable),
                  style: TextButton.styleFrom(
                    foregroundColor: colors.accentText,
                    minimumSize: const Size(44, 44),
                  ),
                  child: Text(
                    _showTable ? l10n.financeHideData : l10n.financeViewData,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(
            container: true,
            label: widget.semanticSummary,
            child: ExcludeSemantics(
              child: _showTable && hasTable
                  ? _ChartTable(
                      columns: widget.tableColumns,
                      rows: widget.tableRows,
                    )
                  : widget.child,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            widget.semanticSummary,
            style: TextStyle(
              fontSize: 12,
              height: 1.35,
              color: colors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChartTable extends StatelessWidget {
  final List<String> columns;
  final List<List<String>> rows;

  const _ChartTable({required this.columns, required this.rows});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Column(
      children: [
        for (var i = 0; i < rows.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: colors.border.withValues(
                    alpha: i == rows.length - 1 ? 0 : 0.4,
                  ),
                ),
              ),
            ),
            child: Row(
              children: [
                for (var c = 0; c < columns.length; c++)
                  Expanded(
                    flex: c == 0 ? 2 : 1,
                    child: Text(
                      c < rows[i].length ? rows[i][c] : '',
                      textAlign: c == 0 ? TextAlign.left : TextAlign.right,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: i == 0 || c == 0
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
