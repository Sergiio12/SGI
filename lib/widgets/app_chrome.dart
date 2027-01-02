// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/design/app_colors.dart';
import '../config/design/tokens.dart';
import '../config/theme.dart';
import '../config/navigation_tabs.dart';
import '../config/routes.dart';
import '../l10n/app_localizations.dart';
import '../providers/notes_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/tasks_provider.dart';
import '../providers/trash_provider.dart';
import '../utils/haptic_helper.dart';
import '../utils/responsive_helper.dart';
import 'navigation_sidebar.dart';

/// Coordinates the active module between the tab host, the shared header and
/// the footer/sidebar shown on pushed screens.
abstract final class AppNavigation {
  static final ValueNotifier<String> activeTabId = ValueNotifier<String>(
    'dashboard',
  );

  static void rememberTab(String tabId) {
    if (AppNavTabs.indexOf(tabId) < 0) return;
    if (activeTabId.value != tabId) activeTabId.value = tabId;
  }

  /// Creation action registered by each module for its floating "+" button.
  static final Map<
    String,
    ({String Function(AppLocalizations) label, VoidCallback action})
  >
  _creationActions = {};

  /// Bumped whenever a module registers or removes its action, so the FAB
  /// rebuilds even when the action lands while the module body is mounting.
  static final ValueNotifier<int> creationActionsRevision = ValueNotifier<int>(
    0,
  );

  static void _notifyCreationActionsChanged() {
    // Modules register in initState, while the host's FAB is built earlier in
    // the same frame; defer the notification until that build has finished.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (creationActionsRevision.hasListeners) {
        creationActionsRevision.value++;
      }
    });
  }

  static void registerCreationAction(
    String tabId, {
    required String Function(AppLocalizations) label,
    required VoidCallback action,
  }) {
    _creationActions[tabId] = (label: label, action: action);
    _notifyCreationActionsChanged();
  }

  static void unregisterCreationAction(String tabId) {
    if (_creationActions.remove(tabId) != null) {
      _notifyCreationActionsChanged();
    }
  }

  static ({String Function(AppLocalizations) label, VoidCallback action})?
      creationActionFor(String tabId) => _creationActions[tabId];

  /// Selects [tabId] and returns to the tab host, closing any pushed screens.
  static void openTab(BuildContext context, String tabId) {
    if (AppNavTabs.indexOf(tabId) < 0) return;
    activeTabId.value = tabId;
    final navigator = Navigator.maybeOf(context);
    if (navigator == null) return;
    navigator.popUntil(
      (route) => route.settings.name == AppRoutes.home || route.isFirst,
    );
  }
}

/// Wraps a pushed page in a MaterialPageRoute that keeps the footer/sidebar
/// visible. The page renders its own AppBar, so the shell adds no header.
MaterialPageRoute<T> appChromeRoute<T>({
  required WidgetBuilder builder,
  RouteSettings? settings,
}) {
  return MaterialPageRoute<T>(
    settings: settings,
    builder: (context) => AppChromeShell(child: builder(context)),
  );
}

/// Shared professional header used on every screen outside the tab host.
class AppChromeHeader extends StatelessWidget implements PreferredSizeWidget {
  final String tabId;
  final int unreadCount;
  final bool hasSidebar;
  final VoidCallback? onOpenMenu;
  final VoidCallback? onOpenNotifications;
  final VoidCallback? onOpenStats;
  final VoidCallback? onOpenSearch;
  final VoidCallback? onOpenHelp;

  const AppChromeHeader({
    super.key,
    required this.tabId,
    this.unreadCount = 0,
    required this.hasSidebar,
    this.onOpenMenu,
    this.onOpenNotifications,
    this.onOpenStats,
    this.onOpenSearch,
    this.onOpenHelp,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final tab = AppNavTabs.byId(tabId);
    void pushOr(String route, VoidCallback? callback) {
      final action = callback ?? () => Navigator.of(context).pushNamed(route);
      action();
    }

    final reduceTransparency = BrainTheme.reduceTransparency;
    final bottomBorder = Border(
      bottom: BorderSide(
        color: colors.border.withValues(alpha: 0.45),
        width: 0.5,
      ),
    );
    return AppBar(
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      flexibleSpace: ClipRect(
        child: reduceTransparency
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.scaffoldBackground,
                  border: bottomBorder,
                ),
              )
            : BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.scaffoldBackground.withValues(alpha: 0.72),
                    border: bottomBorder,
                  ),
                ),
              ),
      ),
      backgroundColor: colors.scaffoldBackground.withValues(alpha: 0.0),
      leading: hasSidebar
          ? null
          : IconButton(
              icon: Icon(Icons.menu_rounded, color: colors.textPrimary),
              tooltip: l10n.sectionMainMenu,
              onPressed: onOpenMenu,
            ),
      title: Row(
        children: [
          Container(
            padding: EdgeInsets.all(BrainSpacing.xs),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [colors.accent, colors.accent.withValues(alpha: 0.7)],
              ),
              borderRadius: BorderRadius.circular(BrainRadius.sm),
            ),
            child: Icon(tab.icon, size: 18, color: colors.onAccent),
          ),
          SizedBox(width: BrainSpacing.md),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                tab.label(l10n),
                maxLines: 1,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),
            ),
          ),
        ],
      ),
      actions: [
        Builder(
          builder: (context) {
            return Semantics(
              button: true,
              label: l10n.officialNotificationsTitle,
              child: IconButton(
                visualDensity: VisualDensity.compact,
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      Icons.notifications_none_rounded,
                      color: colors.textSecondary,
                    ),
                    if (unreadCount > 0)
                      Positioned(
                        right: -7,
                        top: -7,
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: colors.red,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: colors.scaffoldBackground,
                              width: 1.5,
                            ),
                          ),
                          child: Text(
                            unreadCount > 99 ? '99+' : '$unreadCount',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: BrainColors.readableOn(colors.red),
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                tooltip: l10n.officialNotificationsTitle,
                onPressed: () => pushOr(AppRoutes.inbox, onOpenNotifications),
              ),
            );
          },
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: Icon(Icons.query_stats_rounded, color: colors.textSecondary),
          tooltip: l10n.statistics,
          onPressed: () => pushOr(AppRoutes.stats, onOpenStats),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: Icon(Icons.search_rounded, color: colors.textSecondary),
          tooltip: l10n.search,
          onPressed: () => pushOr(AppRoutes.search, onOpenSearch),
        ),
        Padding(
          padding: EdgeInsets.only(right: BrainSpacing.sm),
          child: IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.help_outline_rounded, color: colors.textTertiary),
            tooltip: l10n.helpTitle,
            onPressed: () => pushOr(AppRoutes.help, onOpenHelp),
          ),
        ),
      ],
    );
  }
}

/// Bottom navigation shared by pushed screens on phone/tablet widths.
class AppChromeFooter extends StatelessWidget {
  final String activeTabId;
  final ValueChanged<String> onTabSelected;

  const AppChromeFooter({
    super.key,
    required this.activeTabId,
    required this.onTabSelected,
  });

  @override
  Widget build(BuildContext context) {
    final rawOrder = context.select<SettingsProvider, String>(
      (s) => s.navbarTabOrder.join(','),
    );
    final rawEnabled = context.select<SettingsProvider, bool>(
      (s) => s.navbarEnabled,
    );
    final storedOrder = rawOrder.isEmpty
        ? const <String>[]
        : rawOrder.split(',');
    final order = storedOrder.length >= AppearanceSettings.minNavbarTabs
        ? storedOrder
        : List<String>.from(AppearanceSettings.defaultNavbarTabOrder);
    final enabled = storedOrder.length >= AppearanceSettings.minNavbarTabs
        ? rawEnabled
        : true;
    if (!enabled || order.length < AppearanceSettings.minNavbarTabs) {
      return const SizedBox.shrink();
    }
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final labelsMode = context.select<SettingsProvider, String>(
      (s) => s.navbarLabelsMode,
    );
    final activeIndex = order.indexOf(activeTabId);
    final hasSelection = activeIndex >= 0;
    final items = order.map((id) => AppNavTabs.byId(id)).toList();
    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: colors.border.withValues(alpha: 0.5),
              width: 1,
            ),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: hasSelection ? activeIndex : 0,
          onTap: (index) {
            if (index >= 0 && index < items.length) {
              HapticHelper.selection();
              onTabSelected(items[index].id);
            }
          },
          type: BottomNavigationBarType.fixed,
          showSelectedLabels: labelsMode != 'never',
          showUnselectedLabels: labelsMode == 'always',
          backgroundColor:
              Theme.of(context).bottomNavigationBarTheme.backgroundColor ??
              colors.surface,
          selectedItemColor: hasSelection
              ? colors.accentText
              : colors.textTertiary,
          unselectedItemColor: colors.textTertiary,
          selectedLabelStyle: TextStyle(
            fontSize: 11,
            fontWeight: hasSelection ? FontWeight.w700 : FontWeight.w500,
            letterSpacing: -0.2,
            color: hasSelection ? colors.accentText : colors.textTertiary,
          ),
          unselectedLabelStyle: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: colors.textTertiary,
          ),
          items: items
              .map(
                (tab) => BottomNavigationBarItem(
                  icon: Icon(tab.icon, size: 22, color: colors.textTertiary),
                  activeIcon: hasSelection
                      ? Container(
                          padding: EdgeInsets.all(BrainSpacing.xs),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                colors.accent.withValues(alpha: 0.2),
                                colors.accent.withValues(alpha: 0.05),
                              ],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                            borderRadius: BorderRadius.circular(BrainRadius.sm),
                          ),
                          child: Icon(tab.icon, size: 22, color: colors.accent),
                        )
                      : Icon(tab.icon, size: 22, color: colors.textTertiary),
                  label: tab.label(l10n),
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}

/// Keeps the footer/sidebar visible on pushed routes, wrapping the screen's
/// own scaffold inside.
///
/// Pushed screens normally bring their own [AppBar] (settings, trash, detail
/// screens, etc.); the shell must not stack a second header above them. Pass
/// [showHeader] only for legacy routes whose child has no header of its own.
class AppChromeShell extends StatefulWidget {
  final Widget child;

  /// Shows the shared module header above [child]. Off by default so a pushed
  /// screen that owns an [AppBar] never renders two navigation headers.
  final bool showHeader;

  const AppChromeShell({
    super.key,
    required this.child,
    this.showHeader = false,
  });

  @override
  State<AppChromeShell> createState() => _AppChromeShellState();
}

class _AppChromeShellState extends State<AppChromeShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  void _selectTab(BuildContext context, String tabId) {
    HapticHelper.selection();
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      _scaffoldKey.currentState?.closeDrawer();
    }
    AppNavigation.openTab(context, tabId);
  }

  Widget _buildSidebar(BuildContext context, String activeTabId) {
    return NavigationSidebar(
      currentIndex: AppNavTabs.indexOf(activeTabId),
      onItemSelected: (index) {
        if (index >= 0 && index < AppNavTabs.all.length) {
          _selectTab(context, AppNavTabs.all[index].id);
        }
      },
    );
  }

  bool _hasChromeProviders(BuildContext context) {
    try {
      context.read<SettingsProvider>();
      context.read<TasksProvider>();
      context.read<NotesProvider>();
      context.read<TrashProvider>();
      return true;
    } catch (_) {
      // Isolated screen tests may mount a route without the full app
      // providers; keep the wrapped screen usable instead of crashing.
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasChromeProviders(context)) return widget.child;
    return ValueListenableBuilder<String>(
      valueListenable: AppNavigation.activeTabId,
      builder: (context, activeTabId, _) {
        final colors = BrainColors.of(context);
        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide =
                constraints.maxWidth > ResponsiveHelper.sidebarWidthThreshold;
            if (isWide) {
              return Scaffold(
                backgroundColor: colors.scaffoldBackground,
                body: Row(
                  children: [
                    SafeArea(child: _buildSidebar(context, activeTabId)),
                    Expanded(
                      child: Scaffold(
                        backgroundColor: colors.scaffoldBackground,
                        appBar: widget.showHeader
                            ? AppChromeHeader(
                                tabId: activeTabId,
                                hasSidebar: true,
                              )
                            : null,
                        body: widget.child,
                      ),
                    ),
                  ],
                ),
              );
            }
            return Scaffold(
              key: _scaffoldKey,
              backgroundColor: colors.scaffoldBackground,
              appBar: widget.showHeader
                  ? AppChromeHeader(
                      tabId: activeTabId,
                      hasSidebar: false,
                      onOpenMenu: () => _scaffoldKey.currentState?.openDrawer(),
                    )
                  : null,
              drawer: Drawer(
                backgroundColor: colors.surface,
                child: SafeArea(
                  bottom: true,
                  child: _buildSidebar(context, activeTabId),
                ),
              ),
              body: SafeArea(top: false, child: widget.child),
              bottomNavigationBar: AppChromeFooter(
                activeTabId: activeTabId,
                onTabSelected: (tabId) => _selectTab(context, tabId),
              ),
            );
          },
        );
      },
    );
  }
}
