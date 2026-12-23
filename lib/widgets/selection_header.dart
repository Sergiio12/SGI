// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../core/floating_ui_state.dart';
import '../l10n/app_localizations.dart';
import 'measured_size.dart';

/// One action offered by the floating selection header.
@immutable
class SelectionAction {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final bool primary;

  const SelectionAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
    this.primary = false,
  });
}

/// Keeps the whole module body in place and reserves exactly the height of the
/// floating batch header while items are selected. The header is measured so a
/// wrapped or narrow layout never leaves a large empty gap below it.
class SelectionScaffold extends StatefulWidget {
  final Widget child;
  final int count;
  final VoidCallback onClear;
  final List<SelectionAction> actions;
  final VoidCallback? onSelectAll;
  final bool allSelected;

  const SelectionScaffold({
    super.key,
    required this.child,
    required this.count,
    required this.onClear,
    required this.actions,
    this.onSelectAll,
    this.allSelected = false,
  });

  @override
  State<SelectionScaffold> createState() => _SelectionScaffoldState();
}

class _SelectionScaffoldState extends State<SelectionScaffold> {
  late final String _floatingSource = 'selection-${identityHashCode(this)}';
  static const double _headerTop = 8;
  static const double _headerGap = 10;
  double _headerHeight = 0;

  bool get _visible => widget.count > 0;

  void _onHeaderSize(Size size) {
    if (!mounted || (size.height - _headerHeight).abs() <= 0.5) return;
    setState(() => _headerHeight = size.height);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncFloatingState();
  }

  @override
  void didUpdateWidget(SelectionScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncFloatingState();
  }

  void _syncFloatingState() {
    // A hidden tab can still be mounted with a selection in progress. It must
    // not keep the fixed messages of the visible tab hidden, so only the
    // active ticker mode (the tab HomeScreen marks as current) owns the bar.
    FloatingUiState.setSource(
      _floatingSource,
      _visible && TickerMode.valuesOf(context).enabled,
    );
  }

  @override
  void dispose() {
    FloatingUiState.setSource(_floatingSource, false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return PopScope(
      canPop: widget.count == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && widget.count > 0) widget.onClear();
      },
      child: Stack(
        children: [
          AnimatedPadding(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.only(
              top: _visible ? _headerHeight + _headerTop + _headerGap : 0,
            ),
            child: widget.child,
          ),
          if (_visible)
            Positioned(
              top: _headerTop,
              left: 12,
              right: 12,
              child: MeasuredSize(
                onChanged: _onHeaderSize,
                child: SelectionHeader(
                  count: widget.count,
                  onClear: widget.onClear,
                  actions: widget.actions,
                  onSelectAll: widget.onSelectAll,
                  allSelected: widget.allSelected,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Floating batch-action panel shared by every selection-enabled screen.
///
/// The header keeps the selection summary and select-all control on its top
/// row, the regular actions as a wrapping group of pills, and destructive
/// actions separated at the trailing edge of the last row.
class SelectionHeader extends StatelessWidget {
  final int count;
  final VoidCallback onClear;
  final List<SelectionAction> actions;
  final VoidCallback? onSelectAll;
  final bool allSelected;

  const SelectionHeader({
    super.key,
    required this.count,
    required this.onClear,
    required this.actions,
    this.onSelectAll,
    this.allSelected = false,
  });

  static bool _isDestructive(BrainColors colors, SelectionAction action) =>
      action.color == colors.red;

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final destructive = actions
        .where((action) => _isDestructive(colors, action))
        .toList();
    final regular = actions
        .where((action) => !_isDestructive(colors, action))
        .toList();
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final panelTop = Color.alphaBlend(
      colors.accent.withValues(alpha: 0.08),
      colors.surface,
    );
    final panelBottom = Color.alphaBlend(
      colors.accent.withValues(alpha: 0.03),
      colors.surface,
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, -12 * (1 - value)),
          child: child,
        ),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [panelTop, panelBottom],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: colors.accent.withValues(alpha: isDark ? 0.30 : 0.24),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.14),
              blurRadius: 28,
              offset: const Offset(0, 14),
            ),
            BoxShadow(
              color: colors.accent.withValues(alpha: isDark ? 0.12 : 0.08),
              blurRadius: 22,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 7,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _HeaderIconButton(
                  icon: Icons.close_rounded,
                  tooltip: l10n.cancel,
                  onTap: onClear,
                ),
                _SelectionCountBadge(count: count),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: Text(
                    l10n.selectionHeaderSummary(count),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.05,
                      height: 1.15,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                if (onSelectAll != null)
                  _HeaderTextButton(
                    icon: allSelected
                        ? Icons.deselect_rounded
                        : Icons.select_all_rounded,
                    label: allSelected ? l10n.deselectAll : l10n.selectAll,
                    onTap: onSelectAll!,
                  ),
              ],
            ),
            if (regular.isNotEmpty || destructive.isNotEmpty) ...[
              const SizedBox(height: 10),
              _SelectionActionBar(
                regular: regular,
                destructive: destructive,
                colors: colors,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SelectionActionBar extends StatelessWidget {
  final List<SelectionAction> regular;
  final List<SelectionAction> destructive;
  final BrainColors colors;

  const _SelectionActionBar({
    required this.regular,
    required this.destructive,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    if (destructive.isEmpty) {
      return _wrap(regular, emphasizeFirst: true);
    }
    if (regular.isEmpty) {
      return _wrap(destructive, emphasizeFirst: false);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        // On narrow phones let destructive actions follow the wrap flow so
        // they do not squeeze the primary pills into extra rows.
        if (constraints.maxWidth < 300) {
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (var i = 0; i < regular.length; i++)
                _action(regular[i], emphasized: regular[i].primary || i == 0),
              for (final action in destructive)
                _action(action, emphasized: false),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: _wrap(regular, emphasizeFirst: true)),
            const SizedBox(width: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final action in destructive)
                  _action(action, emphasized: false),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _wrap(List<SelectionAction> list, {required bool emphasizeFirst}) =>
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (var i = 0; i < list.length; i++)
            _action(
              list[i],
              emphasized: list[i].primary || (emphasizeFirst && i == 0),
            ),
        ],
      );

  Widget _action(SelectionAction action, {required bool emphasized}) => Tooltip(
    message: action.label,
    child: _HeaderAction(action: action, emphasized: emphasized),
  );
}

class _HeaderAction extends StatelessWidget {
  final SelectionAction action;
  final bool emphasized;

  const _HeaderAction({required this.action, required this.emphasized});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final enabled = action.onPressed != null;
    final destructive = SelectionHeader._isDestructive(colors, action);
    final hue = action.color ?? colors.accent;
    final foreground = action.color == null
        ? colors.accentText
        : colors.readableText(action.color!);

    final Color background;
    final BorderSide side;
    if (destructive) {
      background = Colors.transparent;
      side = BorderSide.none;
    } else if (emphasized) {
      background = hue.withValues(alpha: 0.14);
      side = BorderSide(color: hue.withValues(alpha: 0.22));
    } else {
      background = Colors.transparent;
      side = BorderSide(color: hue.withValues(alpha: 0.34));
    }

    return Semantics(
      button: true,
      enabled: enabled,
      label: action.label,
      child: Opacity(
        opacity: enabled ? 1 : 0.42,
        child: Material(
          color: background,
          shape: StadiumBorder(side: side),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: action.onPressed,
            customBorder: const StadiumBorder(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 38, minWidth: 44),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: destructive ? 4 : 9,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(action.icon, size: 16, color: foreground),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        action.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.05,
                          color: foreground,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderTextButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _HeaderTextButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(100),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 38, minWidth: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 16, color: colors.accentText),
                    const SizedBox(width: 4),
                    Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: colors.accentText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectionCountBadge extends StatelessWidget {
  final int count;

  const _SelectionCountBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final darkAccent = Color.lerp(colors.accent, Colors.black, 0.14)!;
    return ExcludeSemantics(
      child: Container(
        constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(100),
          gradient: LinearGradient(
            colors: [colors.accent, darkAccent],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: colors.accent.withValues(alpha: 0.28),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            '$count',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              height: 1.0,
              color: colors.onAccent,
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = Color.alphaBlend(
      colors.textPrimary.withValues(alpha: isDark ? 0.08 : 0.045),
      colors.surface,
    );
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: Material(
          color: fill,
          shape: CircleBorder(
            side: isDark
                ? BorderSide.none
                : BorderSide(color: colors.border.withValues(alpha: 0.9)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 38,
              height: 38,
              child: Icon(icon, size: 19, color: colors.textSecondary),
            ),
          ),
        ),
      ),
    );
  }
}
