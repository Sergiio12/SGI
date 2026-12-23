// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../config/design/tokens.dart';
import '../l10n/app_localizations.dart';
import '../services/app_control_service.dart';
import '../utils/haptic_helper.dart';

const Map<String, String> _captureModuleIds = <String, String>{
  'task': 'tasks',
  'note': 'notes',
  'project': 'projects',
  'goal': 'goals',
  'diary': 'diary',
  'finance': 'finance',
  'trip': 'trips',
};

/// Whether the signed app-control feed currently allows creating [type].
bool isQuickCaptureEnabled(String type) {
  final moduleId = _captureModuleIds[type];
  return moduleId == null ||
      AppControlService.current.value.isModuleEnabled(moduleId);
}

/// Floating action button that opens the capture menu.
///
/// The menu is a bottom sheet instead of a growing column of mini buttons: a
/// phone in landscape cannot fit eight stacked actions, and the sheet keeps
/// every destination reachable with one thumb and a readable label.
class QuickCaptureFAB extends StatefulWidget {
  final Function(String type) onCapture;

  const QuickCaptureFAB({super.key, required this.onCapture});

  @override
  State<QuickCaptureFAB> createState() => _QuickCaptureFABState();
}

class _QuickCaptureFABState extends State<QuickCaptureFAB> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  void _openMenu(BuildContext context) {
    HapticHelper.light();
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: BrainColors.of(context).card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(BrainRadius.xl),
        ),
      ),
      builder: (_) => _QuickCaptureMenu(onCapture: widget.onCapture),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed && !reduceMotion ? 0.94 : 1.0,
        duration: reduceMotion ? Duration.zero : BrainAnimation.fast,
        curve: Curves.easeOutCubic,
        child: FloatingActionButton(
          onPressed: () => _openMenu(context),
          tooltip: AppLocalizations.of(context).quickCapture,
          backgroundColor: colors.accent,
          foregroundColor: colors.onAccent,
          elevation: 3,
          highlightElevation: 6,
          child: const Icon(Icons.add, size: 24),
        ),
      ),
    );
  }
}

class _QuickCaptureMenu extends StatelessWidget {
  final Function(String type) onCapture;

  const _QuickCaptureMenu({required this.onCapture});

  void _select(BuildContext context, String type) {
    HapticHelper.medium();
    Navigator.pop(context);
    // The destination may itself be a route or a sheet; wait until this one
    // has started closing so the two transitions do not fight.
    unawaited(Future<void>.delayed(Duration.zero, () => onCapture(type)));
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final showTask = isQuickCaptureEnabled('task');
    final destinations = <_CaptureDestination>[
      _CaptureDestination(
        type: 'note',
        icon: Icons.note_add_outlined,
        label: l10n.note,
        color: colors.green,
      ),
      _CaptureDestination(
        type: 'project',
        icon: Icons.create_new_folder_outlined,
        label: l10n.project,
        color: colors.orange,
      ),
      _CaptureDestination(
        type: 'goal',
        icon: Icons.track_changes_outlined,
        label: l10n.goal,
        color: colors.accent,
      ),
      _CaptureDestination(
        type: 'diary',
        icon: Icons.auto_stories_rounded,
        label: l10n.diary,
        color: colors.purple,
      ),
      _CaptureDestination(
        type: 'finance',
        icon: Icons.account_balance_wallet_rounded,
        label: l10n.financeTitle,
        color: colors.green,
      ),
      _CaptureDestination(
        type: 'trip',
        icon: Icons.flight_takeoff_rounded,
        label: l10n.trip,
        color: colors.cyan,
      ),
    ].where((destination) => isQuickCaptureEnabled(destination.type)).toList();
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          BrainSpacing.xl,
          BrainSpacing.xs,
          BrainSpacing.xl,
          BrainSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(BrainSpacing.sm),
                  decoration: BoxDecoration(
                    color: colors.accentContainer,
                    borderRadius: BorderRadius.circular(BrainRadius.sm),
                  ),
                  child: Icon(
                    Icons.bolt_rounded,
                    color: colors.accent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: BrainSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.quickCapture,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      Text(
                        l10n.quickCaptureMenuHint,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.3,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close_rounded, color: colors.textSecondary),
                  tooltip: l10n.cancel,
                ),
              ],
            ),
            const SizedBox(height: BrainSpacing.md),
            if (showTask)
              _PrimaryCaptureTile(onTap: () => _select(context, 'task')),
            if (showTask) const SizedBox(height: BrainSpacing.lg),
            if (destinations.isNotEmpty)
              LayoutBuilder(
                builder: (context, constraints) {
                  const spacing = BrainSpacing.sm;
                  final tileWidth = (constraints.maxWidth - spacing) / 2;
                  return Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    children: [
                      for (final destination in destinations)
                        SizedBox(
                          width: tileWidth,
                          child: _DestinationTile(
                            destination: destination,
                            onTap: () => _select(context, destination.type),
                          ),
                        ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _PrimaryCaptureTile extends StatelessWidget {
  final VoidCallback onTap;

  const _PrimaryCaptureTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: l10n.createTask,
      child: Material(
        color: colors.accentContainer,
        borderRadius: BorderRadius.circular(BrainRadius.md),
        child: InkWell(
          key: const ValueKey('quick-capture-task'),
          borderRadius: BorderRadius.circular(BrainRadius.md),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(BrainSpacing.md),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(BrainSpacing.sm),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(BrainRadius.sm),
                  ),
                  child: Icon(
                    Icons.edit_note_rounded,
                    color: colors.accent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: BrainSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.createTask,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.quickCaptureSyntax,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.3,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_rounded,
                  size: 18,
                  color: colors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CaptureDestination {
  final String type;
  final IconData icon;
  final String label;
  final Color color;

  const _CaptureDestination({
    required this.type,
    required this.icon,
    required this.label,
    required this.color,
  });
}

class _DestinationTile extends StatelessWidget {
  final _CaptureDestination destination;
  final VoidCallback onTap;

  const _DestinationTile({required this.destination, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Semantics(
      button: true,
      label: destination.label,
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(BrainRadius.md),
        child: InkWell(
          key: ValueKey('quick-capture-${destination.type}'),
          borderRadius: BorderRadius.circular(BrainRadius.md),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(
              horizontal: BrainSpacing.md,
              vertical: BrainSpacing.sm,
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: destination.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(BrainRadius.sm),
                  ),
                  child: Icon(
                    destination.icon,
                    size: 18,
                    color: destination.color,
                  ),
                ),
                const SizedBox(width: BrainSpacing.sm),
                Expanded(
                  child: Text(
                    destination.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
        ),
      ),
    );
  }
}
