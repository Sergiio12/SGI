// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/navigation_tabs.dart';
import '../config/routes.dart';
import '../config/design/app_colors.dart';
import '../config/design/tokens.dart';
import '../models/note.dart';
import '../l10n/app_localizations.dart';
import '../providers/settings_provider.dart';
import '../providers/tasks_provider.dart';
import '../providers/trash_provider.dart';
import '../providers/notes_provider.dart';
import '../utils/haptic_helper.dart';

class NavigationSidebar extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onItemSelected;

  const NavigationSidebar({
    super.key,
    required this.currentIndex,
    required this.onItemSelected,
  });

  @override
  State<NavigationSidebar> createState() => _NavigationSidebarState();
}

class _NavigationSidebarState extends State<NavigationSidebar> {
  late bool _mainSectionExpanded;
  late bool _planningSectionExpanded;
  late double _sidebarWidth;
  bool _isResizing = false;

  final _minWidth = 200.0;
  final _maxWidth = 360.0;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider>();
    _sidebarWidth = settings.sidebarWidth
        .toDouble()
        .clamp(_minWidth, _maxWidth)
        .toDouble();
    _mainSectionExpanded = settings.sidebarMainExpanded;
    _planningSectionExpanded = settings.sidebarPlanningExpanded;
  }

  /// Pushed routes must not inherit an open drawer from the previous screen:
  /// leaving the drawer mounted behind them makes it pop open again on return
  /// and breaks the pushed screen's header transition.
  void _pushFromSidebar(String route, {Object? arguments}) {
    final scaffold = Scaffold.maybeOf(context);
    if (scaffold != null && scaffold.isDrawerOpen) {
      scaffold.closeDrawer();
    }
    Navigator.pushNamed(context, route, arguments: arguments);
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final tasks = context.watch<TasksProvider>();
    final trash = context.watch<TrashProvider>();
    final settings = context.watch<SettingsProvider>();
    final notes = context.watch<NotesProvider>();

    _SidebarItemData itemFor(NavTabSpec tab) => _SidebarItemData(
      tab.icon,
      tab.label(l10n),
      AppNavTabs.indexOf(tab.id),
      tab.id == 'tasks' ? tasks.totalTasks : null,
      null,
    );

    // The sidebar keeps the same order and indices as [AppNavTabs] so that the
    // selection made here maps 1:1 to the tab shown by the home screen.
    const primaryTabIds = {'dashboard', 'calendar'};
    final hidden = settings.hiddenTabs.toSet();
    final primaryItems = AppNavTabs.all
        .where(
          (tab) => primaryTabIds.contains(tab.id) && !hidden.contains(tab.id),
        )
        .map(itemFor)
        .toList();
    final planningItems = AppNavTabs.all
        .where(
          (tab) => !primaryTabIds.contains(tab.id) && !hidden.contains(tab.id),
        )
        .map(itemFor)
        .toList();

    final secondaryItems = <_SidebarItemData>[];

    return MouseRegion(
      cursor: _isResizing
          ? SystemMouseCursors.resizeLeftRight
          : MouseCursor.defer,
      child: GestureDetector(
        onHorizontalDragUpdate: (details) {
          setState(() {
            _sidebarWidth = (_sidebarWidth + details.delta.dx).clamp(
              _minWidth,
              _maxWidth,
            );
            _isResizing = true;
          });
        },
        onHorizontalDragEnd: (_) {
          setState(() => _isResizing = false);
          final width = _sidebarWidth.round();
          if (width != settings.sidebarWidth) {
            context.read<SettingsProvider>().setSidebarWidth(width);
          }
        },
        child: Container(
          width: _sidebarWidth,
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(
              right: BorderSide(
                color: colors.border.withValues(alpha: 0.4),
                width: 1,
              ),
            ),
          ),
          child: Column(
            children: [
              _buildBrandHeader(l10n),
              _buildSearchBar(l10n),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  physics: const ClampingScrollPhysics(),
                  children: [
                    _buildSection(
                      title: l10n.sectionMainMenu,
                      isExpanded: _mainSectionExpanded,
                      onToggle: () {
                        setState(
                          () => _mainSectionExpanded = !_mainSectionExpanded,
                        );
                        settings.setSidebarMainExpanded(_mainSectionExpanded);
                      },
                      children: [
                        ...primaryItems.map((item) => _buildNavItem(item)),
                        if (secondaryItems.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          ...secondaryItems.map((item) => _buildNavItem(item)),
                        ],
                      ],
                    ),
                    _buildSection(
                      title: l10n.sectionPlanning,
                      isExpanded: _planningSectionExpanded,
                      onToggle: () {
                        setState(
                          () => _planningSectionExpanded =
                              !_planningSectionExpanded,
                        );
                        settings.setSidebarPlanningExpanded(
                          _planningSectionExpanded,
                        );
                      },
                      children: [
                        ...planningItems.map((item) => _buildNavItem(item)),
                      ],
                    ),
                    if (notes.recentNotes.isNotEmpty)
                      _buildRecentNotes(notes, l10n),
                  ],
                ),
              ),
              _buildBottomSection(trash, l10n, settings),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(_SidebarItemData item) {
    if (item.customTap != null) {
      return _SidebarNavItem(
        icon: item.icon,
        label: item.label,
        badgeCount: item.count,
        onTap: item.customTap!,
      );
    }
    final active = widget.currentIndex == item.index;
    return _SidebarNavItem(
      icon: item.icon,
      label: item.label,
      isActive: active,
      badgeCount: item.count,
      onTap: () {
        HapticHelper.selection();
        widget.onItemSelected(item.index!);
      },
    );
  }

  Widget _buildBrandHeader(AppLocalizations l10n) {
    final colors = BrainColors.of(context);
    return GestureDetector(
      onTap: () => _pushFromSidebar(AppRoutes.settings),
      child: Container(
        padding: EdgeInsets.fromLTRB(
          BrainSpacing.lg,
          BrainSpacing.xl,
          BrainSpacing.lg,
          BrainSpacing.lg,
        ),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: colors.border.withValues(alpha: 0.3)),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [colors.accent, colors.blue],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: colors.accent.withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.psychology_rounded,
                size: 22,
                color: BrainColors.readableOn(colors.accent),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SGI',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                      letterSpacing: -0.3,
                    ),
                  ),
                  Text(
                    l10n.appTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10, color: colors.textTertiary),
                  ),
                ],
              ),
            ),
            Tooltip(
              message: l10n.settings,
              child: Icon(
                Icons.settings_outlined,
                size: 16,
                color: colors.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar(AppLocalizations l10n) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        BrainSpacing.md,
        BrainSpacing.sm,
        BrainSpacing.md,
        BrainSpacing.xs,
      ),
      child: Material(
        color: colors.card.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _pushFromSidebar(AppRoutes.search),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Icon(
                  Icons.search_rounded,
                  size: 16,
                  color: colors.textTertiary,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    l10n.search,
                    style: TextStyle(fontSize: 12, color: colors.textTertiary),
                  ),
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _removeRecentNote(BuildContext context, NotesProvider notes, Note note) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(100, 100, 100, 100),
      color: colors.card,
      items: [
        PopupMenuItem(
          value: 'remove',
          child: Row(
            children: [
              Icon(Icons.close, size: 18, color: colors.red),
              const SizedBox(width: 10),
              Text(
                l10n.removeFromRecent,
                style: TextStyle(color: colors.textPrimary),
              ),
            ],
          ),
        ),
      ],
    ).then((value) {
      if (value == 'remove') {
        notes.dismissFromRecent(note.id);
      }
    });
  }

  Widget _buildRecentNotes(NotesProvider notes, AppLocalizations l10n) {
    final colors = BrainColors.of(context);
    final recent = notes.recentNotes.take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
          child: Row(
            children: [
              Icon(
                Icons.history_rounded,
                size: 11,
                color: colors.textTertiary,
              ),
              const SizedBox(width: 6),
              Text(
                AppLocalizations.of(context).sortRecent.toUpperCase(),
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: colors.textTertiary,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
        ),
        ...recent.map(
          (note) => InkWell(
            onTap: () =>
                _pushFromSidebar(AppRoutes.noteEditor, arguments: note.id),
            onLongPress: () => _removeRecentNote(context, notes, note),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Row(
                children: [
                  Text(
                    note.emoji.isNotEmpty ? note.emoji : '📄',
                    style: const TextStyle(fontSize: 14),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      note.title.isNotEmpty ? note.title : l10n.untitled,
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomSection(
    TrashProvider trash,
    AppLocalizations l10n,
    SettingsProvider settings,
  ) {
    final colors = BrainColors.of(context);

    return Container(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: colors.border.withValues(alpha: 0.3)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(6, 2, 6, 8),
            child: Row(
              children: [
                Expanded(
                  child: _SidebarBottomItem(
                    icon: Icons.delete_outline_rounded,
                    label: l10n.trash,
                    badge: trash.totalItems > 0
                        ? trash.totalItems.toString()
                        : null,
                    onTap: () {
                      HapticHelper.selection();
                      _pushFromSidebar(AppRoutes.trash);
                    },
                  ),
                ),
                Expanded(
                  child: _SidebarBottomItem(
                    icon: Icons.settings_outlined,
                    label: l10n.settings,
                    onTap: () {
                      HapticHelper.selection();
                      _pushFromSidebar(AppRoutes.settings);
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required bool isExpanded,
    required VoidCallback onToggle,
    required List<Widget> children,
  }) {
    final colors = BrainColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              BrainSpacing.md,
              BrainSpacing.sm,
              BrainSpacing.md,
              BrainSpacing.xs,
            ),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    title.toUpperCase(),
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: colors.textTertiary,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const Spacer(),
                AnimatedRotation(
                  turns: isExpanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 14,
                    color: colors.textTertiary.withValues(alpha: 0.4),
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedCrossFade(
          firstChild: Padding(
            padding: EdgeInsets.symmetric(horizontal: BrainSpacing.xs),
            child: Column(children: children),
          ),
          secondChild: const SizedBox.shrink(),
          crossFadeState: isExpanded
              ? CrossFadeState.showFirst
              : CrossFadeState.showSecond,
          duration: const Duration(milliseconds: 200),
        ),
      ],
    );
  }
}

// ─── DATA CLASSES ────────────────────────────────────────────────

class _SidebarItemData {
  final IconData icon;
  final String label;
  final int? index;
  final int? count;
  final VoidCallback? customTap;
  const _SidebarItemData(
    this.icon,
    this.label,
    this.index,
    this.count,
    this.customTap,
  );
}

// ─── NAV ITEM ────────────────────────────────────────────────────

class _SidebarNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;
  final int? badgeCount;

  const _SidebarNavItem({
    required this.icon,
    required this.label,
    this.isActive = false,
    required this.onTap,
    this.badgeCount,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final accent = colors.accent;
    return Semantics(
      label: label,
      button: true,
      selected: isActive,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(BrainRadius.sm),
            child: Container(
              padding: const EdgeInsets.only(
                left: 10,
                right: 8,
                top: 7,
                bottom: 7,
              ),
              decoration: BoxDecoration(
                color: isActive
                    ? accent.withValues(alpha: 0.08)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(BrainRadius.sm),
              ),
              child: Row(
                children: [
                  if (isActive)
                    Container(
                      width: 3,
                      height: 16,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(2),
                        boxShadow: [
                          BoxShadow(
                            color: accent.withValues(alpha: 0.4),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                    )
                  else
                    const SizedBox(width: 11),
                  Icon(
                    icon,
                    size: 17,
                    color: isActive ? accent : colors.textSecondary,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: isActive
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: isActive ? accent : colors.textPrimary,
                      ),
                    ),
                  ),
                  if (badgeCount != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: isActive
                            ? accent.withValues(alpha: 0.12)
                            : colors.border.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        badgeCount! > 99 ? '99+' : '$badgeCount',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: isActive ? accent : colors.textTertiary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── SIDEBAR BOTTOM ITEM ─────────────────────────────────────────

class _SidebarBottomItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? badge;
  final VoidCallback onTap;

  const _SidebarBottomItem({
    required this.icon,
    required this.label,
    this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final accent = colors.accent;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(BrainRadius.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: colors.textSecondary),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: colors.textPrimary,
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    badge!,
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w700,
                      color: accent,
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
