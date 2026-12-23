// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:provider/provider.dart';
import '../config/navigation_tabs.dart';
import '../config/routes.dart';
import '../config/design/app_colors.dart';
import '../config/theme.dart';
import '../config/design/tokens.dart';
import '../l10n/app_localizations.dart';
import '../models/goal.dart';
import '../models/official_notification.dart';
import '../providers/tasks_provider.dart';
import '../providers/projects_provider.dart';
import '../providers/notes_provider.dart';
import '../providers/goals_provider.dart';
import '../providers/trips_provider.dart';
import '../providers/settings_provider.dart';
import '../services/app_control_service.dart';
import '../providers/diary_provider.dart';
import '../providers/finance_provider.dart';
import '../services/changelog_service.dart';
import '../services/notification_service.dart';
import '../services/official_notification_service.dart';
import '../utils/notification_service_v2.dart';
import '../utils/haptic_helper.dart';
import '../utils/responsive_helper.dart';
import '../widgets/load_error_screen.dart';
import '../widgets/navigation_sidebar.dart';
import '../widgets/app_chrome.dart';
import '../widgets/collection_header_visibility.dart';
import '../widgets/fixed_message_rules.dart';
import '../widgets/quick_capture_fab.dart';
import '../widgets/quick_capture_sheet.dart';
import '../widgets/quick_create_sheets.dart';
import '../widgets/keyboard_aware_padding.dart';
import '../widgets/app_update_dialog.dart';
import '../widgets/changelog_dialog.dart';
import 'dashboard/dashboard_screen.dart';
import 'tasks/tasks_screen.dart';
import 'projects/projects_screen.dart';
import 'goals/goals_screen.dart';
import 'notes/notes_screen.dart';
import 'diary/diary_screen.dart';
import '../features/finance/presentation/finance_screen.dart';
import 'books/books_screen.dart';
import 'calendar/calendar_screen.dart';
import 'gym/gym_screen.dart';
import 'media/media_screen.dart';
import 'games/games_screen.dart';
import 'medications/medications_screen.dart';
import 'parking/parking_screen.dart';
import '../features/finance/presentation/widgets/transaction_dialog.dart';
import 'trips/trip_form_sheet.dart';
import 'trips/trips_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Scaffold(
      backgroundColor: colors.scaffoldBackground,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [colors.accent, colors.blue],
                  ),
                  borderRadius: BorderRadius.circular(BrainRadius.lg),
                ),
                child: Icon(Icons.psychology, color: colors.onAccent, size: 32),
              ),
              const SizedBox(height: BrainSpacing.xl),
              Text(
                AppLocalizations.of(context).appTitle,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: colors.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: BrainSpacing.xxxl),
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: colors.accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;
  bool _fabVisible = true;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // Keep visited destinations mounted. A second-brain is used in bursts:
  // switching from Tasks to Notes and back must not reset a search, scroll
  // position, board mode or an in-progress filter. Unvisited modules remain
  // lazy because some of them request permissions or load remote collections.
  final Map<String, Widget> _screenCache = {};
  List<OfficialNotification> _officialNotifications = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // A new home root is a new app session: dismissed global notices may
    // return, while in-session screen changes keep them hidden.
    FixedMessageRules.beginSession();
    final settings = context.read<SettingsProvider>();
    final landingIndex = AppNavTabs.indexOf(settings.landingTabId);
    final lastIndex = settings.resumeLastTab
        ? AppNavTabs.indexOf(settings.lastTabId)
        : -1;
    _currentIndex = lastIndex >= 0
        ? lastIndex
        : (landingIndex >= 0 ? landingIndex : 0);
    AppNavigation.activeTabId.value = AppNavTabs.all[_currentIndex].id;
    AppNavigation.activeTabId.addListener(_onExternalTabRequest);
    // Collection screens share one collapsed state; restore the saved choice
    // before the first header is built.
    collectionHeaderCollapsed.value = settings.collectionHeadersCollapsed;
    collectionHeaderCollapsed.addListener(_onCollectionHeaderCollapsedChanged);
    AppControlService.current.addListener(_onAppControlChanged);
    unawaited(_loadCachedOfficialNotifications());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.openPendingNotificationRoute();
    });
    // The first time the user opens a new build, the app tells what that
    // build brought. It is offered once per build and never on a fresh
    // install, which has no previous version to compare against. Remote
    // #MAJOR announcements only run when there is no bundled changelog to
    // show, so the user never gets two modals on the same launch.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      unawaited(_syncOfficialNotifications());
      final changelogShown = await ChangelogDialog.showIfPending(context);
      if (changelogShown || !mounted) return;
      await AppUpdateDialog.showIfPending(context);
    });
  }

  @override
  void dispose() {
    collectionHeaderCollapsed.removeListener(
      _onCollectionHeaderCollapsedChanged,
    );
    AppControlService.current.removeListener(_onAppControlChanged);
    WidgetsBinding.instance.removeObserver(this);
    AppNavigation.activeTabId.removeListener(_onExternalTabRequest);
    super.dispose();
  }

  void _onExternalTabRequest() {
    if (!mounted) return;
    final index = AppNavTabs.indexOf(AppNavigation.activeTabId.value);
    if (index < 0 || index == _currentIndex) return;
    _selectTab(index);
  }

  void _onCollectionHeaderCollapsedChanged() {
    if (!mounted) return;
    unawaited(
      context.read<SettingsProvider>().setCollectionHeadersCollapsed(
        collectionHeaderCollapsed.value,
      ),
    );
  }

  void _onAppControlChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // A user can keep the app open for days; the next resume is the natural
    // moment to check for a new #MAJOR change. The service throttles the
    // network call and skips hidden routes.
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(_syncOfficialNotifications());
      unawaited(AppUpdateDialog.showIfPending(context));
    }
  }

  List<({String id, String title, IconData icon, Widget screen})> _tabsBuilder(
    BuildContext context,
  ) => AppNavTabs.all.map((tab) => _tabDataFromId(context, tab.id)).toList();

  Widget _screenForId(String tabId) {
    switch (tabId) {
      case 'dashboard':
        return DashboardScreen(onOpenTab: _openTabById);
      case 'calendar':
        return const CalendarScreen();
      case 'tasks':
        return const TasksScreen();
      case 'projects':
        return const ProjectsScreen();
      case 'goals':
        return const GoalsScreen();
      case 'notes':
        return const NotesScreen();
      case 'diary':
        return const DiaryScreen();
      case 'finance':
        return FinanceScreen(onExitToSgi: () => _openTabById('dashboard'));
      case 'trips':
        return const TripsScreen();
      case 'parking':
        return const ParkingScreen();
      case 'media':
        return const MediaScreen();
      case 'games':
        return const GamesScreen();
      case 'books':
        return const BooksScreen();
      case 'medications':
        return const MedicationsScreen();
      case 'gym':
        return const GymScreen();
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _ensureScreenForId(String tabId) {
    return _screenCache.putIfAbsent(tabId, () => _screenForId(tabId));
  }

  /// Switches to a module from a dashboard card.
  void _openTabById(String tabId) {
    final index = AppNavTabs.indexOf(tabId);
    if (index < 0 || index == _currentIndex) return;
    _selectTab(index);
  }

  void _selectTab(int index) {
    if (index < 0 || index >= AppNavTabs.all.length) return;
    final id = AppNavTabs.all[index].id;
    setState(() {
      _currentIndex = index;
      _fabVisible = true;
    });
    AppNavigation.rememberTab(id);
    // Stored even when "resume last tab" is off, so enabling it later starts
    // from the module that was actually in use.
    unawaited(context.read<SettingsProvider>().setLastTabId(id));
  }

  ({String id, String title, IconData icon, Widget screen}) _tabDataFromId(
    BuildContext context,
    String tabId,
  ) {
    final tab = AppNavTabs.byId(tabId);
    return (
      id: tabId,
      title: tab.label(AppLocalizations.of(context)),
      icon: tab.icon,
      // Do not eagerly mount every module. Some screens request permissions or
      // load external collections in initState; they should stay lazy until the
      // user visits them for the first time.
      screen: AppControlService.current.value.isModuleEnabled(tab.id)
          ? (_screenCache[tab.id] ?? const SizedBox.shrink())
          : _ModuleDisabledScreen(moduleId: tab.id),
    );
  }

  List<({String id, String title, IconData icon, Widget screen})>
  _navTabsFromOrder(BuildContext context, List<String> order) {
    return order.map((id) => _tabDataFromId(context, id)).toList();
  }

  void _onTabChanged(
    List<({String id, String title, IconData icon, Widget screen})> navTabs,
    int index,
  ) {
    HapticHelper.selection();
    if (index >= navTabs.length) return;
    _setCurrentTabById(navTabs[index]);
  }

  void _onSidebarTabChanged(int index) {
    HapticHelper.selection();
    if (index >= AppNavTabs.all.length) return;
    _selectTab(index);
  }

  void _setCurrentTabById(
    ({String id, String title, IconData icon, Widget screen}) target,
  ) {
    final idx = AppNavTabs.indexOf(target.id);
    _selectTab(idx == -1 ? 0 : idx);
  }

  void _handleQuickCapture(String type) {
    if (!isQuickCaptureEnabled(type)) return;
    switch (type) {
      case 'task':
        unawaited(_showQuickTaskDialog());
        break;
      case 'project':
        unawaited(_quickCreateProject());
        break;
      case 'goal':
        unawaited(_quickCreateGoal());
        break;
      case 'note':
        unawaited(_quickCreateNote());
        break;
      case 'diary':
        unawaited(_quickCreateDiary());
        break;
      case 'finance':
        unawaited(_showTransactionDialog());
        break;
      case 'trip':
        unawaited(_quickCreateTrip());
        break;
    }
  }

  Future<void> _quickCreateProject() async {
    final result = await showQuickProjectSheet(context);
    if (result == null || !mounted) return;
    await context.read<ProjectsProvider>().addProject(
      title: result.title,
      description: result.body,
    );
  }

  Future<void> _quickCreateGoal() async {
    final result = await showQuickGoalSheet(context);
    if (result == null || !mounted) return;
    await context.read<GoalsProvider>().addGoal(
      title: result.title,
      description: result.body,
      horizon: result.horizon ?? GoalHorizon.quarterly,
    );
  }

  Future<void> _quickCreateNote() async {
    final result = await showQuickNoteSheet(context);
    if (result == null || !mounted) return;
    await context.read<NotesProvider>().addNote(
      title: result.title,
      content: result.body,
    );
  }

  Future<void> _quickCreateDiary() async {
    final result = await showQuickDiarySheet(context);
    if (result == null || !mounted) return;
    await context.read<DiaryProvider>().addEntry(
      title: result.title,
      content: result.body,
      date: DateTime.now(),
    );
  }

  Future<void> _showTransactionDialog() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: BrainColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => KeyboardAwarePadding(
        child: TransactionDialog(provider: context.read<FinanceProvider>()),
      ),
    );
  }

  Future<void> _quickCreateTrip() async {
    final result = await TripFormSheet.show(context);
    if (result == null || !mounted) return;
    await context.read<TripsProvider>().addTrip(
      title: result.title,
      description: result.description,
      destination: result.destination,
      latitude: result.latitude,
      longitude: result.longitude,
      startDate: result.startDate,
      endDate: result.endDate,
      status: result.status,
      photos: result.photos,
      notes: result.notes,
      companion: result.companion,
      rating: result.rating,
    );
  }

  /// Opens the parsed quick capture sheet and stores the resulting task.
  ///
  /// The sheet understands dates, priorities, tags and projects written in
  /// plain language, so capturing a task no longer means filling a form.
  Future<void> _showQuickTaskDialog() async {
    final result = await QuickCaptureSheet.show(context);
    if (result == null || !mounted) return;
    await QuickCaptureSheet.commit(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final tasksLoaded = context.select<TasksProvider, bool>((p) => p.isLoaded);
    final projectsLoaded = context.select<ProjectsProvider, bool>(
      (p) => p.isLoaded,
    );
    final notesLoaded = context.select<NotesProvider, bool>((p) => p.isLoaded);
    final goalsLoaded = context.select<GoalsProvider, bool>((p) => p.isLoaded);
    final loadFailed =
        context.select<TasksProvider, bool>((p) => p.loadFailed) ||
        context.select<ProjectsProvider, bool>((p) => p.loadFailed) ||
        context.select<NotesProvider, bool>((p) => p.loadFailed) ||
        context.select<GoalsProvider, bool>((p) => p.loadFailed);
    if (!tasksLoaded || !projectsLoaded || !notesLoaded || !goalsLoaded) {
      // A provider that failed stays unloaded on purpose (its list is empty and
      // saving it would delete the stored documents). Retry or restore from the
      // recovery action; never show empty data as if the load had succeeded.
      if (loadFailed) {
        return LoadErrorScreen(
          onRetry: _retryLoading,
          onRestoreBackup: _openBackupRestore,
        );
      }
      return const _LoadingScreen();
    }

    final tabs = _tabsBuilder(context);
    // List identity changes on every SettingsProvider read, so select a
    // stable string and rebuild only when the actual order changes.
    final rawOrder = context.select<SettingsProvider, String>(
      (s) => s.navbarTabOrder.join(','),
    );
    final rawEnabled = context.select<SettingsProvider, bool>(
      (s) => s.navbarEnabled,
    );
    final storedOrder = rawOrder.isEmpty
        ? const <String>[]
        : rawOrder.split(',');
    final navbarOrder = storedOrder.length >= AppearanceSettings.minNavbarTabs
        ? storedOrder
        : List<String>.from(AppearanceSettings.defaultNavbarTabOrder);
    final navbarEnabled = storedOrder.length >= AppearanceSettings.minNavbarTabs
        ? rawEnabled
        : true;
    final navTabs = _navTabsFromOrder(context, navbarOrder);
    final currentTab = _currentIndex < tabs.length
        ? tabs[_currentIndex]
        : tabs[0];
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide =
            constraints.maxWidth > ResponsiveHelper.sidebarWidthThreshold;
        // Finance owns its adaptive shell inside SGI; the host keeps its app
        // bar (module switcher) but yields the navigation chrome to it.
        final isFinance = currentTab.id == 'finance';
        // Calendar already has its own day creation action and tap-to-create
        // slots; a second floating button would cover it at the fold.
        final ownsCreationAction =
            isFinance || currentTab.id == 'calendar';
        // Read it from the LayoutBuilder's own context: Provider only allows
        // select during the build of that widget, not from the State's context
        // while the builder runs during layout.
        final labelsMode = context.select<SettingsProvider, String>(
          (settings) => settings.navbarLabelsMode,
        );

        if (isWide) {
          // ── WIDE: Sidebar + Body (no bottom nav, no hamburger) ──
          return Scaffold(
            backgroundColor: colors.scaffoldBackground,
            body: Row(
              children: [
                if (!isFinance)
                  SafeArea(
                    child: NavigationSidebar(
                      currentIndex: _currentIndex,
                      onItemSelected: _onSidebarTabChanged,
                    ),
                  ),
                Expanded(
                  child: Scaffold(
                    backgroundColor: colors.scaffoldBackground,
                    extendBody: false,
                    appBar: _buildAppBar(
                      context,
                      currentTab,
                      hasSidebar: !isFinance,
                    ),
                    body: SafeArea(
                      child: _buildBodyArea(
                        context,
                        tabs,
                        screenId: currentTab.id,
                      ),
                    ),
                    floatingActionButton: ownsCreationAction
                        ? null
                        : _buildQuickCaptureFab(context),
                  ),
                ),
              ],
            ),
          );
        }

        // ── NARROW: Drawer + Bottom Nav ──
        return Scaffold(
          key: _scaffoldKey,
          extendBody: false,
          appBar: _buildAppBar(context, currentTab, hasSidebar: false),
          drawer: Drawer(
            backgroundColor: colors.surface,
            child: SafeArea(
              bottom: true,
              child: NavigationSidebar(
                currentIndex: _currentIndex,
                onItemSelected: (index) {
                  _selectTab(index);
                  Navigator.pop(context);
                },
              ),
            ),
          ),
          body: SafeArea(
            child: _buildBodyArea(context, tabs, screenId: currentTab.id),
          ),
          floatingActionButton: ownsCreationAction
              ? null
              : _buildQuickCaptureFab(context),
          bottomNavigationBar: navbarEnabled && navTabs.isNotEmpty && !isFinance
              ? _buildBottomNav(navTabs, labelsMode)
              : null,
        );
      },
    );
  }

  /// Keeps the quick-capture button out of the reading path while the user
  /// scrolls down; the next upward scroll or idle state brings it back.
  bool _handleUserScroll(UserScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    final direction = notification.direction;
    if (direction == ScrollDirection.reverse && _fabVisible) {
      setState(() => _fabVisible = false);
    } else if ((direction == ScrollDirection.forward ||
            direction == ScrollDirection.idle) &&
        !_fabVisible) {
      setState(() => _fabVisible = true);
    }
    return false;
  }

  Widget _buildQuickCaptureFab(BuildContext context) {
    const captureTypes = [
      'task',
      'note',
      'project',
      'goal',
      'diary',
      'finance',
      'trip',
    ];
    if (!captureTypes.any(isQuickCaptureEnabled)) {
      return const SizedBox.shrink();
    }
    final animate = !MediaQuery.of(context).disableAnimations;
    final duration = animate
        ? BrainTheme.scaleDuration(BrainAnimation.fast)
        : Duration.zero;
    return AnimatedOpacity(
      opacity: _fabVisible ? 1 : 0,
      duration: duration,
      curve: Curves.easeOutCubic,
      child: AnimatedScale(
        scale: _fabVisible ? 1 : 0.85,
        duration: duration,
        curve: Curves.easeOutCubic,
        child: IgnorePointer(
          ignoring: !_fabVisible,
          child: QuickCaptureFAB(onCapture: _handleQuickCapture),
        ),
      ),
    );
  }

  /// Keeps the whole module (banner, selector, search header and content)
  /// below a visible success confirmation.
  ///
  /// The confirmation lives in the root overlay, so without this reservation
  /// it covers the search header of every module. The reservation is applied
  /// in the same frame the overlay publishes its height: animating it would
  /// leave the header under the card while the padding catches up.
  Widget _buildBodyArea(
    BuildContext context,
    List<({String id, String title, IconData icon, Widget screen})> tabs, {
    required String screenId,
  }) {
    return NotificationListener<UserScrollNotification>(
      onNotification: _handleUserScroll,
      child: FixedMessageScreenScope(
        screenId: screenId,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Two very long confirmations can measure almost the whole window.
            // Keep a minimum strip for the module so the reservation can never
            // exceed the available height.
            final maxInset = math.max(0.0, constraints.maxHeight - 56);
            return ValueListenableBuilder<double>(
              valueListenable: MessageLayout.successInset,
              builder: (context, successInset, child) => Padding(
                padding: EdgeInsets.only(
                  top: successInset.clamp(0.0, maxInset).toDouble(),
                ),
                child: child,
              ),
              // One area for every tab: changing its key or widget type would
              // dispose the IndexedStack below and wipe every tab's state.
              child: _buildBody(context, tabs),
            );
          },
        ),
      ),
    );
  }

  /// Re-runs the initial loads after a storage failure.
  void _retryLoading() {
    context.read<TasksProvider>().loadTasks();
    context.read<ProjectsProvider>().loadProjects();
    context.read<NotesProvider>().loadNotes();
    context.read<GoalsProvider>().loadGoals();
  }

  void _openBackupRestore() {
    Navigator.of(context).pushNamed(AppRoutes.data, arguments: true);
  }

  void _openHelp() => Navigator.pushNamed(context, AppRoutes.help);

  Future<void> _loadCachedOfficialNotifications() async {
    final settings = context.read<SettingsProvider>();
    final feed = await OfficialNotificationService.loadCached(settings);
    if (!mounted) return;
    setState(() => _officialNotifications = feed.items);
  }

  Future<void> _openNotifications() async {
    await Navigator.pushNamed(context, AppRoutes.inbox);
    if (!mounted) return;
    await _loadCachedOfficialNotifications();
  }

  /// Refreshes the public feed; the service throttles the request and shows a
  /// local notification for the newest new announcement. It never throws.
  Future<void> _syncOfficialNotifications() async {
    if (!mounted) return;
    // Same guard as the #MAJOR check: without a usable build number we are not
    // in a real app (widget tests), and a pending HTTP timeout would outlive
    // the tree.
    final installedBuild = await ChangelogService.currentBuild();
    if (!mounted || installedBuild <= 0) return;
    final feed = await OfficialNotificationService.refresh(
      context.read<SettingsProvider>(),
    );
    if (!mounted) return;
    setState(() => _officialNotifications = feed.items);
  }

  Widget _appLogo(BuildContext context, IconData icon) {
    final colors = BrainColors.of(context);
    return Container(
      padding: EdgeInsets.all(BrainSpacing.xs),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [colors.accent, colors.accent.withValues(alpha: 0.7)],
        ),
        borderRadius: BorderRadius.circular(BrainRadius.sm),
      ),
      child: Icon(icon, size: 18, color: colors.onAccent),
    );
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    ({String id, String title, IconData icon, Widget screen}) currentTab, {
    required bool hasSidebar,
  }) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final seenNotificationIds = context.select<SettingsProvider, Set<String>>(
      (settings) => settings.officialNotificationSeenIds,
    );
    return AppBar(
      elevation: 0,
      flexibleSpace: ClipRRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            color: colors.scaffoldBackground.withValues(alpha: 0.7),
          ),
        ),
      ),
      backgroundColor: colors.scaffoldBackground.withValues(alpha: 0.0),
      leading: hasSidebar
          ? null
          : IconButton(
              icon: Icon(Icons.menu_rounded, color: colors.textPrimary),
              tooltip: AppLocalizations.of(context).sectionMainMenu,
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
      title: Row(
        children: [
          Hero(
            tag: 'app_logo',
            flightShuttleBuilder:
                (
                  flightContext,
                  animation,
                  flightDirection,
                  fromHeroContext,
                  toHeroContext,
                ) {
                  return _appLogo(context, currentTab.icon);
                },
            child: _appLogo(context, currentTab.icon),
          ),
          SizedBox(width: BrainSpacing.md),
          Flexible(
            // The module title must stay readable next to the four compact
            // actions. Long names shrink a little instead of losing letters.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                currentTab.title,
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
            final unread = _officialNotifications
                .where(
                  (notification) => !notification.isRead(seenNotificationIds),
                )
                .length;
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
                    if (unread > 0)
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
                            unread > 99 ? '99+' : '$unread',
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
                onPressed: _openNotifications,
              ),
            );
          },
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: Icon(Icons.query_stats_rounded, color: colors.textSecondary),
          tooltip: l10n.statistics,
          onPressed: () => Navigator.pushNamed(context, AppRoutes.stats),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: Icon(Icons.search_rounded, color: colors.textSecondary),
          tooltip: AppLocalizations.of(context).search,
          onPressed: () => Navigator.pushNamed(context, AppRoutes.search),
        ),
        Padding(
          padding: EdgeInsets.only(right: BrainSpacing.sm),
          child: IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.help_outline_rounded, color: colors.textTertiary),
            tooltip: AppLocalizations.of(context).helpTitle,
            onPressed: _openHelp,
          ),
        ),
      ],
    );
  }

  Widget _buildBody(
    BuildContext context,
    List<({String id, String title, IconData icon, Widget screen})> tabs,
  ) {
    // Keep visited destinations alive instead of recreating them inside an
    // AnimatedSwitcher. This preserves scroll positions, filters and draft
    // form state while the user moves through the knowledge graph.
    final activeIndex = _currentIndex >= 0 && _currentIndex < tabs.length
        ? _currentIndex
        : 0;
    return IndexedStack(
      index: activeIndex,
      children: [
        for (var i = 0; i < tabs.length; i++)
          TickerMode(
            enabled: i == activeIndex,
            child: FixedMessageScreenScope(
              screenId: AppNavTabs.all[i].id,
              // Hidden destinations stay mounted to preserve their state, but
              // their heroes must stay out of route transitions: a tag shared
              // by two mounted tabs would otherwise abort the transition.
              child: RepaintBoundary(
                child: HeroMode(
                  enabled: i == activeIndex,
                  child: i == activeIndex
                      ? _ensureScreenForId(AppNavTabs.all[i].id)
                      : (_screenCache[AppNavTabs.all[i].id] ??
                            const SizedBox.shrink()),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildBottomNav(
    List<({String id, String title, IconData icon, Widget screen})> tabs,
    String labelsMode,
  ) {
    final fullTabs = _tabsBuilder(context);
    if (tabs.length < AppearanceSettings.minNavbarTabs) {
      return const SizedBox.shrink();
    }
    final currentFullTab = _currentIndex < fullTabs.length
        ? fullTabs[_currentIndex]
        : fullTabs[0];
    final navIndex = tabs.indexWhere(
      (t) => t.title == currentFullTab.title && t.icon == currentFullTab.icon,
    );
    final clampedIndex = navIndex >= 0 ? navIndex : 0;
    // A destination that is not in the configured bar (for example one opened
    // from the drawer) must not highlight the first tab as if it were current.
    final hasSelection = navIndex >= 0;
    final colors = BrainColors.of(context);
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: colors.border.withValues(alpha: 0.5),
                  width: 1,
                ),
              ),
            ),
            child: BottomNavigationBar(
              currentIndex: clampedIndex,
              onTap: (index) => _onTabChanged(tabs, index),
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
              items: tabs
                  .map(
                    (tab) => BottomNavigationBarItem(
                      icon: Icon(
                        tab.icon,
                        size: 22,
                        color: colors.textTertiary,
                      ),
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
                                borderRadius: BorderRadius.circular(
                                  BrainRadius.sm,
                                ),
                              ),
                              child: Icon(
                                tab.icon,
                                size: 22,
                                color: colors.accent,
                              ),
                            )
                          : Icon(
                              tab.icon,
                              size: 22,
                              color: colors.textTertiary,
                            ),
                      label: tab.title,
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Safe placeholder shown when the remote control disables a module.
class _ModuleDisabledScreen extends StatelessWidget {
  final String moduleId;

  const _ModuleDisabledScreen({required this.moduleId});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final label = AppNavTabs.byId(moduleId).label(l10n);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: colors.orange.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Icon(
                  Icons.lock_outline_rounded,
                  size: 34,
                  color: colors.orange,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                l10n.moduleDisabledTitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.moduleDisabledMessage(label),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
