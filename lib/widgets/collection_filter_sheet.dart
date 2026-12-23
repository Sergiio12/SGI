// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../utils/format_prefs.dart';

/// What the user chose in a [showCollectionFilterSheet] sheet.
enum CollectionFilterAction { apply, clear }

/// Bottom sheet shared by the module lists so their filters look and behave
/// the same everywhere.
///
/// [builder] receives the sheet's [StateSetter]; the screen keeps its selected
/// values in local variables and rebuilds the sections with it.
Future<CollectionFilterAction?> showCollectionFilterSheet(
  BuildContext context, {
  required Widget Function(StateSetter setModalState) builder,
  String? title,
  String? Function()? validate,
}) {
  return showModalBottomSheet<CollectionFilterAction>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    constraints: const BoxConstraints(maxWidth: 620),
    builder: (sheetContext) {
      String? applyError;
      return StatefulBuilder(
        builder: (context, setModalState) {
          final l10n = AppLocalizations.of(context);
          final colors = BrainColors.of(context);
          final height = MediaQuery.sizeOf(context).height * 0.88;
          return Container(
            height: height,
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(26),
              ),
              border: Border(
                top: BorderSide(color: colors.border.withValues(alpha: 0.6)),
              ),
            ),
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 10, 10),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.tune_rounded,
                          size: 18,
                          color: colors.accent,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          title ?? l10n.filter,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.close,
                        onPressed: () => Navigator.pop(context),
                        icon: Icon(
                          Icons.close_rounded,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: colors.border.withValues(alpha: 0.5)),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                    child: builder(setModalState),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border(
                      top: BorderSide(
                        color: colors.border.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (applyError != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.error_outline,
                                  size: 16,
                                  color: colors.red,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    applyError!,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: colors.readableText(colors.red),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => Navigator.pop(
                                  context,
                                  CollectionFilterAction.clear,
                                ),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 44),
                                  side: BorderSide(color: colors.border),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: Text(l10n.clearFilters),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton(
                                onPressed: () {
                                  final error = validate?.call();
                                  if (error != null) {
                                    setModalState(() => applyError = error);
                                    return;
                                  }
                                  Navigator.pop(
                                    context,
                                    CollectionFilterAction.apply,
                                  );
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: colors.accent,
                                  foregroundColor: colors.onAccent,
                                  minimumSize: const Size(0, 44),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: Text(l10n.apply),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

/// Titled box that groups a filter's controls, with an optional "all" action.
class CollectionFilterSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget child;

  const CollectionFilterSection({
    super.key,
    required this.icon,
    required this.title,
    required this.child,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: colors.card.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: colors.border.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: colors.accent),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: colors.textSecondary,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              if (actionLabel != null && onAction != null)
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    foregroundColor: colors.accentText,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    actionLabel!,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          // ListTile paints its ink on the nearest Material; without this the
          // section background hides it (Flutter 3.50 debug assertion).
          Material(type: MaterialType.transparency, child: child),
        ],
      ),
    );
  }
}

/// Selectable pill inside a [CollectionFilterSection].
class CollectionFilterOptionChip extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;
  final IconData? icon;
  final String? emoji;
  final VoidCallback onTap;

  const CollectionFilterOptionChip({
    super.key,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
    this.icon,
    this.emoji,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Material(
      color: selected
          ? color.withValues(alpha: 0.14)
          : colors.surface.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected
                  ? color.withValues(alpha: 0.45)
                  : colors.border.withValues(alpha: 0.7),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null)
                Icon(
                  icon,
                  size: 12,
                  color: selected ? color : colors.textTertiary,
                )
              else if (emoji != null)
                Text(emoji!, style: const TextStyle(fontSize: 12))
              else
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(right: 5),
                  decoration: BoxDecoration(
                    color: selected ? color : colors.textTertiary,
                    shape: BoxShape.circle,
                  ),
                ),
              if (icon != null || emoji != null) const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? colors.readableText(color)
                      : colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One-line switch used by the "extra filters" section.
class CollectionFilterSwitch extends StatelessWidget {
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  const CollectionFilterSwitch({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      contentPadding: EdgeInsets.zero,
      dense: true,
      visualDensity: VisualDensity.compact,
      activeThumbColor: colors.accent,
      title: Text(
        title,
        style: TextStyle(fontSize: 13.5, color: colors.textPrimary),
      ),
    );
  }
}

/// Date range selector that clears itself when [onChanged] receives null.
class CollectionFilterDateRange extends StatelessWidget {
  final DateTimeRange? range;
  final Color color;
  final ValueChanged<DateTimeRange?> onChanged;

  const CollectionFilterDateRange({
    super.key,
    required this.range,
    required this.color,
    required this.onChanged,
  });

  Future<void> _pick(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: range ?? DateTimeRange(start: today, end: today),
      helpText: l10n.selectDateRange,
      saveText: l10n.apply,
      cancelText: l10n.cancel,
    );
    if (selected == null) return;
    if (!context.mounted) return;
    onChanged(
      DateTimeRange(
        start: DateTime(
          selected.start.year,
          selected.start.month,
          selected.start.day,
        ),
        end: DateTime(selected.end.year, selected.end.month, selected.end.day),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final hasRange = range != null;
    return Material(
      color: hasRange
          ? color.withValues(alpha: 0.1)
          : colors.surface.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () => _pick(context),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: hasRange
                  ? color.withValues(alpha: 0.45)
                  : colors.border.withValues(alpha: 0.7),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.calendar_month_rounded,
                size: 16,
                color: hasRange ? color : colors.textTertiary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  hasRange
                      ? collectionDateRangeLabel(range!)
                      : l10n.selectDateRange,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: hasRange ? FontWeight.w600 : FontWeight.w500,
                    color: hasRange
                        ? colors.readableText(color)
                        : colors.textSecondary,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: hasRange ? color : colors.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Single date with its own clear action, for filters that need a start and an
/// end date separately instead of a picker-limited range.
class CollectionFilterDateField extends StatelessWidget {
  final DateTime? date;
  final String placeholder;
  final Color color;
  final ValueChanged<DateTime?> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;

  const CollectionFilterDateField({
    super.key,
    required this.date,
    required this.placeholder,
    required this.color,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
  });

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: date ?? now,
      firstDate: firstDate ?? DateTime(2000),
      lastDate: lastDate ?? DateTime(2100),
    );
    if (picked == null || !context.mounted) return;
    onChanged(DateTime(picked.year, picked.month, picked.day));
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final hasDate = date != null;
    return Material(
      color: hasDate
          ? color.withValues(alpha: 0.1)
          : colors.surface.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () => _pick(context),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: hasDate
                  ? color.withValues(alpha: 0.45)
                  : colors.border.withValues(alpha: 0.7),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.calendar_month_rounded,
                size: 16,
                color: hasDate ? color : colors.textTertiary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  hasDate ? FormatPrefs.formatDate(date!) : placeholder,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: hasDate ? FontWeight.w600 : FontWeight.w500,
                    color: hasDate
                        ? colors.readableText(color)
                        : colors.textSecondary,
                  ),
                ),
              ),
              if (hasDate)
                Semantics(
                  button: true,
                  label: l10n.clear,
                  child: GestureDetector(
                    onTap: () => onChanged(null),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: colors.textTertiary,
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

String collectionDateRangeLabel(DateTimeRange range) =>
    '${FormatPrefs.formatDate(range.start)} – '
    '${FormatPrefs.formatDate(range.end)}';

/// Whole-day range check shared by the filters that use dates.
bool matchesCollectionDateRange(DateTime? date, DateTimeRange? range) {
  if (range == null) return true;
  if (date == null) return false;
  final day = DateTime(date.year, date.month, date.day);
  return !day.isBefore(range.start) && !day.isAfter(range.end);
}
