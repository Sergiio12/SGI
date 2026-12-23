// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';

/// Adds multi-selection to a card without changing the card itself.
///
/// A long press enters selection mode, taps toggle the item and the card's own
/// buttons are disabled while selecting so a bulk action cannot hit one row by
/// accident. The selected item gets an accent outline and a check badge.
class SelectableCard extends StatelessWidget {
  final Widget child;
  final bool selectionMode;
  final bool selected;
  final VoidCallback onLongPress;
  final VoidCallback onSelect;
  final BorderRadius borderRadius;

  const SelectableCard({
    super.key,
    required this.child,
    required this.selectionMode,
    required this.selected,
    required this.onLongPress,
    required this.onSelect,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: l10n.selectionToggle,
      child: GestureDetector(
        onLongPress: selectionMode ? null : onLongPress,
        child: Stack(
        children: [
          IgnorePointer(ignoring: selectionMode, child: child),
          if (selectionMode)
            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                borderRadius: borderRadius,
                child: InkWell(
                  onTap: onSelect,
                  borderRadius: borderRadius,
                  child: selected
                      ? DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: borderRadius,
                            border: Border.all(color: colors.accent, width: 2),
                          ),
                          child: const SizedBox.expand(),
                        )
                      : const SizedBox.expand(),
                ),
              ),
            ),
          if (selectionMode)
            Positioned(
              top: 8,
              right: 8,
              child: IgnorePointer(
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? colors.accent : colors.card,
                    border: Border.all(
                      color: selected
                          ? colors.accent
                          : colors.border.withValues(alpha: 0.8),
                      width: 2,
                    ),
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: colors.accent.withValues(alpha: 0.35),
                              blurRadius: 8,
                            ),
                          ]
                        : null,
                  ),
                  child: selected
                      ? Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: colors.onAccent,
                        )
                      : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
