// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../../../config/design/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/value_objects/finance_period.dart';
import 'finance_tokens.dart';

/// Global period selector for Overview and analytics. Keeps Día/Mes/Año on one
/// row, with previous/next/today controls large enough to tap comfortably.
class FinancePeriodSelector extends StatelessWidget {
  final FinancePeriodKind kind;
  final String periodLabel;
  final ValueChanged<FinancePeriodKind> onKindChanged;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToday;

  const FinancePeriodSelector({
    super.key,
    required this.kind,
    required this.periodLabel,
    required this.onKindChanged,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    Widget segment(String label, FinancePeriodKind value) {
      final selected = kind == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onKindChanged(value),
            child: Container(
              constraints: const BoxConstraints(
                minHeight: FinanceTokens.minTouchTarget,
              ),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? colors.accent : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: ExcludeSemantics(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? colors.onAccent : colors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: colors.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colors.hairline),
                  ),
                  child: Row(
                    children: [
                      segment(l10n.financeDaily, FinancePeriodKind.day),
                      segment(l10n.financeMonthly, FinancePeriodKind.month),
                      segment(l10n.financeYearly, FinancePeriodKind.year),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: l10n.today,
                onPressed: onToday,
                constraints: const BoxConstraints(
                  minWidth: FinanceTokens.minTouchTarget,
                  minHeight: FinanceTokens.minTouchTarget,
                ),
                style: IconButton.styleFrom(
                  backgroundColor: colors.card,
                  side: BorderSide(color: colors.hairline),
                ),
                icon: Icon(
                  Icons.today_outlined,
                  size: 19,
                  color: colors.accentText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              IconButton(
                tooltip: l10n.previousPeriod,
                onPressed: onPrevious,
                constraints: const BoxConstraints(
                  minWidth: FinanceTokens.minTouchTarget,
                  minHeight: FinanceTokens.minTouchTarget,
                ),
                icon: Icon(
                  Icons.chevron_left_rounded,
                  color: colors.textSecondary,
                ),
              ),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  label: '${l10n.financePeriod}: $periodLabel',
                  child: ExcludeSemantics(
                    child: AnimatedSwitcher(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      child: Text(
                        periodLabel,
                        key: ValueKey(periodLabel),
                        textAlign: TextAlign.center,
                        softWrap: true,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.nextPeriod,
                onPressed: onNext,
                constraints: const BoxConstraints(
                  minWidth: FinanceTokens.minTouchTarget,
                  minHeight: FinanceTokens.minTouchTarget,
                ),
                icon: Icon(
                  Icons.chevron_right_rounded,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
