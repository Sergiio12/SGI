// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../config/routes.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/diary_provider.dart';
import '../../providers/settings_provider.dart';
import '../../models/diary_entry.dart';
import '../../services/diary_export_service.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/calendar_day.dart';
import '../../utils/format_prefs.dart';
import '../../utils/notification_service_v2.dart';
import '../../utils/search_text.dart';
import '../../utils/status_helpers.dart';
import '../../widgets/load_error_screen.dart';
import '../../widgets/pagination_bar.dart';
import '../../widgets/permission_status_banner.dart';
import '../../widgets/search_field.dart';
import '../../widgets/section_tip_banner.dart';
import '../../widgets/selectable_card.dart';
import '../../widgets/selection_header.dart';
import '../../widgets/safe_area_scaffold.dart';
import '../../widgets/skeleton_card.dart';
import '../../utils/share_outcome.dart';

class DiaryScreen extends StatefulWidget {
  const DiaryScreen({super.key});

  @override
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  String _searchQuery = '';
  bool _showSearch = false;
  final _searchController = TextEditingController();
  DateTime? _selectedFilterDay;
  final _exportService = DiaryExportService();
  final _scrollController = ScrollController();
  int _currentPage = 0;
  int _pageSize = 10;
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  void _enterSelection(String id) {
    setState(() {
      _selectionMode = true;
      _selectedIds.add(id);
    });
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) _selectionMode = false;
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _toggleSelectAll(List<DiaryEntry> entries) {
    setState(() {
      final all =
          entries.isNotEmpty &&
          entries.every((entry) => _selectedIds.contains(entry.id));
      if (all) {
        _selectedIds.removeAll(entries.map((entry) => entry.id));
        if (_selectedIds.isEmpty) _selectionMode = false;
      } else {
        _selectionMode = true;
        _selectedIds.addAll(entries.map((entry) => entry.id));
      }
    });
  }

  Future<void> _exportSelected() async {
    final l10n = AppLocalizations.of(context);
    final selected = context
        .read<DiaryProvider>()
        .entries
        .where((entry) => _selectedIds.contains(entry.id))
        .toList();
    if (selected.isEmpty) return;
    final outcome = await _exportService.exportToPdf(selected);
    if (!mounted || outcome == ShareOutcome.cancelled) return;
    if (outcome == ShareOutcome.shared) {
      showSuccessNotification(l10n.diaryExportSuccess);
    } else {
      showErrorDialog(l10n.diaryExportError);
    }
  }

  Future<void> _deleteSelected(DiaryProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDeleteConfirmation(context);
    if (!confirmed) return;
    final selected = provider.entries
        .where((entry) => _selectedIds.contains(entry.id))
        .toList();
    if (selected.isEmpty) return;
    final deleted = await provider.batchDelete(
      selected.map((entry) => entry.id),
    );
    if (!deleted || !mounted) return;
    _exitSelectionMode();
    showSuccessNotification(
      l10n.diaryEntryDeleted,
      actionLabel: l10n.undo,
      onAction: () {
        for (final entry in selected) {
          provider.restoreEntry(entry);
        }
      },
    );
  }

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider>();
    final mode = DiaryViewMode.values.firstWhere(
      (mode) => mode.name == settings.screenDefault('diary_view'),
      orElse: () => DiaryViewMode.month,
    );
    if (mode != context.read<DiaryProvider>().viewMode) {
      context.read<DiaryProvider>().applyInitialViewMode(mode);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Consumer<DiaryProvider>(
      builder: (context, provider, _) {
        if (!provider.isLoaded) {
          if (provider.loadFailed) {
            return LoadErrorScreen(
              onRetry: () => context.read<DiaryProvider>().loadEntries(),
            );
          }
          return const SafeAreaScaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: SkeletonList(itemHeight: 96),
            ),
          );
        }

        final baseEntries = _searchQuery.isEmpty
            ? provider.entriesForSelectedPeriod
            : provider.searchEntries(_searchQuery);

        final entries = _selectedFilterDay != null
            ? baseEntries
                  .where(
                    (e) =>
                        e.date.year == _selectedFilterDay!.year &&
                        e.date.month == _selectedFilterDay!.month &&
                        e.date.day == _selectedFilterDay!.day,
                  )
                  .toList()
            : baseEntries;

        final totalPages = _pageSize > 0
            ? (entries.length / _pageSize).ceil().clamp(1, 9999)
            : 1;
        if (_currentPage >= totalPages) _currentPage = totalPages - 1;
        final pageStart = _currentPage * _pageSize;
        final pageEnd = (pageStart + _pageSize).clamp(0, entries.length);
        final pageEntries = entries.sublist(pageStart, pageEnd);
        final groups = _groupEntriesByDate(pageEntries);

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: SelectionScaffold(
            count: _selectedIds.length,
            onClear: _exitSelectionMode,
            allSelected:
                entries.isNotEmpty &&
                entries.every((entry) => _selectedIds.contains(entry.id)),
            onSelectAll: () => _toggleSelectAll(entries),
            actions: [
              SelectionAction(
                icon: Icons.picture_as_pdf_outlined,
                label: l10n.sharePdf,
                onPressed: () => _exportSelected(),
              ),
              SelectionAction(
                icon: Icons.delete_outline,
                label: l10n.delete,
                color: BrainColors.of(context).red,
                onPressed: () => _deleteSelected(provider),
              ),
            ],
            child: RefreshIndicator(
              onRefresh: () => provider.loadEntries(),
              child: CustomScrollView(
                controller: _scrollController,
                slivers: [
                  const SliverToBoxAdapter(child: PermissionStatusBanner()),
                  const SliverToBoxAdapter(
                    child: SectionTipBanner(screenId: 'diary'),
                  ),
                  SliverToBoxAdapter(
                    child: _buildJournalHeader(context, provider, l10n),
                  ),
                  SliverToBoxAdapter(
                    child: _buildTopBar(context, provider, l10n),
                  ),
                  if (_showSearch)
                    SliverToBoxAdapter(child: _buildSearchBar(l10n)),
                  if (provider.viewMode == DiaryViewMode.month)
                    SliverToBoxAdapter(
                      child: _buildCalendar(context, provider, l10n),
                    ),
                  if (provider.viewMode == DiaryViewMode.week)
                    SliverToBoxAdapter(
                      child: _buildWeekStrip(context, provider, l10n),
                    ),
                  if (_selectedFilterDay != null)
                    SliverToBoxAdapter(
                      child: _buildDayFilterChip(context, provider, l10n),
                    ),
                  if (provider.allTags.isNotEmpty)
                    SliverToBoxAdapter(
                      child: _buildTagFilter(context, provider, l10n),
                    ),
                  if (provider.pinnedEntries.isNotEmpty &&
                      _selectedFilterDay == null &&
                      _searchQuery.isEmpty)
                    SliverToBoxAdapter(
                      child: _buildPinnedSection(context, provider, l10n),
                    ),
                  if (entries.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _buildEmptyState(context, provider, l10n),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                      // One sliver child per day, built on demand: the journal used
                      // to build the card of every entry of every day up front.
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => _buildDateGroup(
                            context,
                            provider,
                            groups[index].key,
                            groups[index].value,
                            l10n,
                          ),
                          childCount: groups.length,
                        ),
                      ),
                    ),
                  if (entries.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          20,
                          0,
                          20,
                          MediaQuery.of(context).padding.bottom + 90,
                        ),
                        child: PaginationControls(
                          currentPage: _currentPage,
                          totalPages: totalPages,
                          totalItems: entries.length,
                          pageSize: _pageSize,
                          onPageChanged: (p) {
                            setState(() => _currentPage = p);
                            _scrollToTop();
                          },
                          onPageSizeChanged: (s) {
                            setState(() {
                              _pageSize = s;
                              _currentPage = 0;
                            });
                            _scrollToTop();
                          },
                          padding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ─── JOURNAL HEADER ─────────────────────────────────────────────

  Widget _buildJournalHeader(
    BuildContext context,
    DiaryProvider provider,
    AppLocalizations l10n,
  ) {
    final colors = BrainColors.of(context);
    final allEntries = provider.entries;
    final currentStreak = _calculateStreak(allEntries);
    final totalEntries = allEntries.length;
    final totalWords = allEntries.fold<int>(
      0,
      (sum, e) =>
          sum +
          plainTextFromRichContent(
            e.content,
          ).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length,
    );

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [colors.accent.withValues(alpha: 0.12), colors.card],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              DateFormat.yMMMMd(
                Localizations.localeOf(context).languageCode,
              ).format(DateTime.now()),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          _buildMiniStats(
            context,
            totalEntries,
            currentStreak,
            totalWords,
            l10n,
          ),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms).slideY(begin: -10, end: 0);
  }

  Widget _buildMiniStats(
    BuildContext context,
    int totalEntries,
    int streak,
    int totalWords,
    AppLocalizations l10n,
  ) {
    return Row(
      children: [
        _miniStat('$totalEntries', Icons.article_outlined, context),
        const SizedBox(width: 8),
        _miniStat('$streak', Icons.local_fire_department_outlined, context),
        const SizedBox(width: 8),
        _miniStat(_formatCount(totalWords), Icons.short_text_outlined, context),
      ],
    );
  }

  Widget _miniStat(String value, IconData icon, BuildContext context) {
    final colors = BrainColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: colors.accent.withValues(alpha: 0.6)),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: colors.textPrimary,
          ),
        ),
      ],
    );
  }

  // ─── TOP BAR (view mode + navigation) ─────────────────────────

  Widget _buildTopBar(
    BuildContext context,
    DiaryProvider provider,
    AppLocalizations l10n,
  ) {
    final colors = BrainColors.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    String periodLabel;
    switch (provider.viewMode) {
      case DiaryViewMode.year:
        periodLabel = '${provider.selectedYear}';
      case DiaryViewMode.month:
        periodLabel = DateFormat(
          'MMMM',
          locale,
        ).format(DateTime(provider.selectedYear, provider.selectedMonth));
      case DiaryViewMode.week:
        final start = provider.weekStart;
        final end = provider.weekEnd;
        final dayFormat = DateFormat('d', locale);
        final monthFormat = DateFormat('MMM', locale);
        periodLabel =
            '${dayFormat.format(start)} ${monthFormat.format(start)} – ${dayFormat.format(end)} ${monthFormat.format(end)}';
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
      child: Row(
        children: [
          // View switcher as icons
          _viewIconBtn(
            context,
            DiaryViewMode.month,
            Icons.calendar_view_month_rounded,
            l10n.diaryViewMonth,
            provider.viewMode == DiaryViewMode.month,
            provider,
          ),
          const SizedBox(width: 2),
          _viewIconBtn(
            context,
            DiaryViewMode.week,
            Icons.view_week_rounded,
            l10n.diaryViewWeek,
            provider.viewMode == DiaryViewMode.week,
            provider,
          ),
          const SizedBox(width: 2),
          const SizedBox(width: 8),
          // Nav arrows
          _navBtn(
            context,
            Icons.chevron_left_rounded,
            () => _navigatePeriod(provider, -1),
            l10n.previousPeriod,
          ),
          Expanded(
            child: GestureDetector(
              onTap: () {
                final now = DateTime.now();
                _currentPage = 0;
                provider.setSelectedYear(now.year);
                provider.setSelectedMonth(now.month);
              },
              child: Text(
                periodLabel,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ),
          _navBtn(
            context,
            Icons.chevron_right_rounded,
            () => _navigatePeriod(provider, 1),
            l10n.nextPeriod,
          ),
          const SizedBox(width: 4),
          // Search toggle
          _iconBtn(
            context,
            _showSearch ? Icons.search_off_rounded : Icons.search_rounded,
            () => setState(() => _showSearch = !_showSearch),
            isActive: _showSearch,
            label: _showSearch ? l10n.close : l10n.search,
          ),
          const SizedBox(width: 2),
          // More menu (export)
          _buildExportMenu(context, l10n),
        ],
      ),
    );
  }

  Widget _viewIconBtn(
    BuildContext context,
    DiaryViewMode mode,
    IconData icon,
    String tooltip,
    bool isActive,
    DiaryProvider provider,
  ) {
    final colors = BrainColors.of(context);
    return Material(
      color: isActive
          ? colors.accent.withValues(alpha: 0.12)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: Semantics(
        button: true,
        label: tooltip,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            HapticHelper.selection();
            setState(() => _currentPage = 0);
            provider.setViewMode(mode);
          },
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(
              icon,
              size: 18,
              color: isActive ? colors.accent : colors.textTertiary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _navBtn(
    BuildContext context,
    IconData icon,
    VoidCallback onTap,
    String label,
  ) {
    final colors = BrainColors.of(context);
    return Material(
      color: colors.card,
      borderRadius: BorderRadius.circular(8),
      child: Semantics(
        button: true,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(icon, size: 18, color: colors.textSecondary),
          ),
        ),
      ),
    );
  }

  Widget _iconBtn(
    BuildContext context,
    IconData icon,
    VoidCallback onTap, {
    bool isActive = false,
    String? label,
  }) {
    final colors = BrainColors.of(context);
    return Material(
      color: isActive ? colors.accent.withValues(alpha: 0.12) : colors.card,
      borderRadius: BorderRadius.circular(8),
      child: Semantics(
        button: true,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(
              icon,
              size: 16,
              color: isActive ? colors.accent : colors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildExportMenu(BuildContext context, AppLocalizations l10n) {
    final colors = BrainColors.of(context);
    return PopupMenuButton<String>(
      onSelected: (value) async {
        final provider = context.read<DiaryProvider>();
        final entries = provider.entriesForSelectedPeriod;
        final outcome = switch (value) {
          'pdf' => await _exportService.exportToPdf(entries),
          'md' => await _exportService.exportToMarkdown(entries),
          _ => await _exportService.exportToJson(entries),
        };
        if (!mounted || outcome == ShareOutcome.cancelled) return;
        if (outcome == ShareOutcome.shared) {
          showSuccessNotification(l10n.diaryExportSuccess);
        } else {
          showErrorDialog(l10n.diaryExportError);
        }
      },
      padding: EdgeInsets.zero,
      offset: const Offset(0, 40),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: colors.card,
      elevation: 4,
      itemBuilder: (_) => [
        PopupMenuItem(
          height: 36,
          value: 'pdf',
          child: _exportItem(
            context,
            Icons.picture_as_pdf_rounded,
            colors.red,
            l10n.diaryExportPDF,
          ),
        ),
        PopupMenuItem(
          height: 36,
          value: 'md',
          child: _exportItem(
            context,
            Icons.description_rounded,
            colors.blue,
            l10n.diaryExportMarkdown,
          ),
        ),
        PopupMenuItem(
          height: 36,
          value: 'json',
          child: _exportItem(
            context,
            Icons.code_rounded,
            colors.orange,
            l10n.diaryExportJSON,
          ),
        ),
      ],
      child: Material(
        color: colors.card,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(
            Icons.more_horiz_rounded,
            size: 16,
            color: colors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _exportItem(
    BuildContext context,
    IconData icon,
    Color color,
    String label,
  ) {
    final colors = BrainColors.of(context);
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Text(label, style: TextStyle(fontSize: 12, color: colors.textPrimary)),
      ],
    );
  }

  // ─── SEARCH ────────────────────────────────────────────────────

  Widget _buildSearchBar(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: AppSearchField(
        controller: _searchController,
        hintText: l10n.diarySearchHint,
        autofocus: true,
        onChanged: (v) => setState(() {
          _searchQuery = v;
          _currentPage = 0;
        }),
        onCleared: () => setState(() {
          _searchQuery = '';
          _currentPage = 0;
        }),
      ),
    );
  }

  // ─── CALENDAR (month view) ─────────────────────────────────────

  Widget _buildCalendar(
    BuildContext context,
    DiaryProvider provider,
    AppLocalizations l10n,
  ) {
    final colors = BrainColors.of(context);
    final daysInMonth = DateTime(
      provider.selectedYear,
      provider.selectedMonth + 1,
      0,
    ).day;
    final weekStart = context.watch<SettingsProvider>().weekStart;
    final leadingBlanks = FormatPrefs.leadingBlanks(
      DateTime(provider.selectedYear, provider.selectedMonth, 1),
      weekStart,
    );
    // Single localized initial per column (English T/T, Spanish X/J...).
    final weekdayLabels = [
      for (var i = 0; i < 7; i++)
        DateFormat.E(l10n.localeName)
            .format(
              DateTime(2024, 1, FormatPrefs.weekdayForColumn(i, weekStart)),
            )
            .substring(0, 1)
            .toUpperCase(),
    ];
    final entryDates = provider.entriesForSelectedPeriod.fold<Map<int, int>>(
      {},
      (map, e) {
        map[e.date.day] = (map[e.date.day] ?? 0) + 1;
        return map;
      },
    );
    final today = DateTime.now();
    final isCurrentMonth =
        today.year == provider.selectedYear &&
        today.month == provider.selectedMonth;

    return Padding(
      key: const ValueKey('diary-calendar'),
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.border.withValues(alpha: 0.15)),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final cellSize = (constraints.maxWidth - 8) / 7;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Weekday headers
                Row(
                  children: List.generate(7, (i) {
                    return SizedBox(
                      width: cellSize,
                      child: Text(
                        weekdayLabels[i],
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: colors.textTertiary,
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 6),
                // Day cells
                Wrap(
                  runSpacing: 2,
                  children: _buildCalendarDays(
                    leadingBlanks,
                    daysInMonth,
                    entryDates,
                    isCurrentMonth,
                    today,
                    cellSize,
                    provider,
                    l10n,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ).animate().fadeIn(duration: 300.ms);
  }

  List<Widget> _buildCalendarDays(
    int leadingBlanks,
    int daysInMonth,
    Map<int, int> entryCounts,
    bool isCurrentMonth,
    DateTime today,
    double cellSize,
    DiaryProvider provider,
    AppLocalizations l10n,
  ) {
    final colors = BrainColors.of(context);
    final List<Widget> days = [];
    for (int i = 0; i < leadingBlanks; i++) {
      days.add(SizedBox(width: cellSize, height: cellSize * 0.85));
    }
    for (int i = 0; i < daysInMonth; i++) {
      final day = i + 1;
      final count = entryCounts[day] ?? 0;
      final hasEntry = count > 0;
      final isToday = isCurrentMonth && today.day == day;
      final intensity = hasEntry ? (count / 4).clamp(0.3, 1.0) : 0.0;

      days.add(
        GestureDetector(
          onTap: () {
            final tappedDate = DateTime(
              provider.selectedYear,
              provider.selectedMonth,
              day,
            );
            _showDayActionDialog(context, provider, tappedDate, l10n);
          },
          child: Container(
            width: cellSize,
            height: cellSize * 0.85,
            decoration: BoxDecoration(
              color: hasEntry
                  ? colors.accent.withValues(alpha: 0.08 + intensity * 0.25)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              border: isToday
                  ? Border.all(color: colors.accent, width: 1.5)
                  : _selectedFilterDay?.day == day &&
                        _selectedFilterDay?.month == provider.selectedMonth
                  ? Border.all(
                      color: colors.accent.withValues(alpha: 0.5),
                      width: 1,
                    )
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$day',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: hasEntry ? FontWeight.w700 : FontWeight.w500,
                    color: isToday
                        ? colors.accent
                        : hasEntry
                        ? colors.textPrimary
                        : colors.textSecondary,
                  ),
                ),
                if (hasEntry)
                  Container(
                    margin: const EdgeInsets.only(top: 1),
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: 0.6),
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return days;
  }

  // ─── WEEK STRIP ────────────────────────────────────────────────

  Widget _buildWeekStrip(
    BuildContext context,
    DiaryProvider provider,
    AppLocalizations l10n,
  ) {
    final colors = BrainColors.of(context);
    final start = provider.weekStart;
    final days = <DateTime>[];
    for (int i = 0; i < 7; i++) {
      days.add(addCalendarDays(start, i));
    }
    final entryDates = provider.entriesForSelectedPeriod
        .map((e) => DateTime(e.date.year, e.date.month, e.date.day))
        .toSet();

    return Padding(
      key: const ValueKey('diary-week-strip'),
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.border.withValues(alpha: 0.15)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: days.map((day) {
            final hasEntry = entryDates.contains(
              DateTime(day.year, day.month, day.day),
            );
            final isToday =
                DateTime.now().day == day.day &&
                DateTime.now().month == day.month &&
                DateTime.now().year == day.year;
            return GestureDetector(
              onTap: () {
                _showDayActionDialog(context, provider, day, l10n);
              },
              child: Container(
                width: 38,
                padding: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(
                  color: hasEntry
                      ? colors.accent.withValues(alpha: 0.1)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: isToday
                      ? Border.all(color: colors.accent, width: 1.5)
                      : _selectedFilterDay?.day == day.day &&
                            _selectedFilterDay?.month == day.month
                      ? Border.all(
                          color: colors.accent.withValues(alpha: 0.4),
                          width: 1,
                        )
                      : null,
                ),
                child: Column(
                  children: [
                    Text(
                      DateFormat.E(
                        l10n.localeName,
                      ).format(day).substring(0, 1).toUpperCase(),
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        color: colors.textTertiary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${day.day}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: hasEntry
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isToday
                            ? colors.accent
                            : hasEntry
                            ? colors.textPrimary
                            : colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ),
    ).animate().fadeIn(duration: 300.ms);
  }

  // ─── DAY FILTER CHIP ───────────────────────────────────────────

  Widget _buildDayFilterChip(
    BuildContext context,
    DiaryProvider provider,
    AppLocalizations l10n,
  ) {
    final colors = BrainColors.of(context);
    if (_selectedFilterDay == null) return const SizedBox.shrink();
    final locale = Localizations.localeOf(context).languageCode;
    final dayStr = DateFormat.yMMMd(locale).format(_selectedFilterDay!);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: colors.accent.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.accent.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.filter_alt_rounded, size: 14, color: colors.accent),
            const SizedBox(width: 6),
            Text(
              dayStr,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.accentText,
              ),
            ),
            const SizedBox(width: 4),
            Semantics(
              button: true,
              label: AppLocalizations.of(context).clear,
              child: GestureDetector(
                onTap: () => setState(() {
                  _selectedFilterDay = null;
                  _currentPage = 0;
                }),
                child: Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: colors.accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── TAG FILTER ────────────────────────────────────────────────

  Widget _buildTagFilter(
    BuildContext context,
    DiaryProvider provider,
    AppLocalizations l10n,
  ) {
    final tags = provider.allTags;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
      child: SizedBox(
        height: 30,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            _filterChip(
              context,
              l10n.diaryAllTags,
              null,
              provider.selectedTag == null,
              provider,
            ),
            const SizedBox(width: 4),
            ...tags.map(
              (tag) => Padding(
                padding: const EdgeInsets.only(right: 4),
                child: _filterChip(
                  context,
                  tag,
                  tag,
                  provider.selectedTag == tag,
                  provider,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(
    BuildContext context,
    String label,
    String? tag,
    bool isSelected,
    DiaryProvider provider,
  ) {
    final colors = BrainColors.of(context);
    return GestureDetector(
      onTap: () {
        HapticHelper.selection();
        provider.setSelectedTag(isSelected ? null : tag);
        setState(() => _currentPage = 0);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected
              ? colors.accent.withValues(alpha: 0.12)
              : colors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? colors.accent.withValues(alpha: 0.3)
                : colors.border.withValues(alpha: 0.2),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: isSelected ? colors.accentText : colors.textSecondary,
          ),
        ),
      ),
    );
  }

  // ─── PINNED SECTION ────────────────────────────────────────────

  Widget _buildPinnedSection(
    BuildContext context,
    DiaryProvider provider,
    AppLocalizations l10n,
  ) {
    final colors = BrainColors.of(context);
    final pinned = provider.pinnedEntries;
    if (pinned.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Row(
              children: [
                Icon(Icons.push_pin_rounded, size: 13, color: colors.orange),
                const SizedBox(width: 4),
                Text(
                  l10n.diaryPinned,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: colors.textTertiary,
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          ),
          ...pinned
              .take(3)
              .map(
                (entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: SelectableCard(
                    selectionMode: _selectionMode,
                    selected: _selectedIds.contains(entry.id),
                    onLongPress: () => _enterSelection(entry.id),
                    onSelect: () => _toggleSelection(entry.id),
                    child: _entryCard(context, provider, entry, l10n),
                  ),
                ),
              ),
        ],
      ),
    );
  }

  // ─── GROUPED ENTRIES ───────────────────────────────────────────

  /// Entries bucketed by day, in the order they were given (the screens pass
  /// them already sorted), so the list can build one day at a time.
  List<MapEntry<String, List<DiaryEntry>>> _groupEntriesByDate(
    List<DiaryEntry> entries,
  ) {
    final grouped = <String, List<DiaryEntry>>{};
    for (final entry in entries) {
      final key = _formatDateKey(entry.date);
      grouped.putIfAbsent(key, () => []).add(entry);
    }
    return grouped.entries.toList();
  }

  Widget _buildDateGroup(
    BuildContext context,
    DiaryProvider provider,
    String dateKey,
    List<DiaryEntry> entries,
    AppLocalizations l10n,
  ) {
    final colors = BrainColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 8),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  dateKey,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.accentText,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                width: 20,
                height: 20,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${entries.length}',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: colors.accentText,
                  ),
                ),
              ),
            ],
          ),
        ),
        ...entries.map(
          (entry) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child:
                SelectableCard(
                      selectionMode: _selectionMode,
                      selected: _selectedIds.contains(entry.id),
                      onLongPress: () => _enterSelection(entry.id),
                      onSelect: () => _toggleSelection(entry.id),
                      child: _entryCard(context, provider, entry, l10n),
                    )
                    .animate()
                    .fadeIn(
                      duration: 350.ms,
                      delay: (entries.indexOf(entry) * 60).ms,
                    )
                    .slideY(
                      begin: 8,
                      end: 0,
                      duration: 350.ms,
                      curve: Curves.easeOutCubic,
                    ),
          ),
        ),
      ],
    );
  }

  // ─── ENTRY CARD (journal page style) ──────────────────────────

  Widget _entryCard(
    BuildContext context,
    DiaryProvider provider,
    DiaryEntry entry,
    AppLocalizations l10n,
  ) {
    final colors = BrainColors.of(context);
    final dateFormat = DateFormat.MMMd(
      Localizations.localeOf(context).languageCode,
    );
    final hasMood = entry.mood != null;
    final hasRating = entry.rating != null;
    final moodColor = hasMood ? _moodColor(entry.mood!) : null;
    final moodTextColor = colors.readableText(moodColor ?? colors.accent);
    final hasPreview =
        entry.content.isNotEmpty &&
        entry.content != '[]' &&
        entry.content != '[{"insert":"\\n"}]';
    final previewText = hasPreview
        ? plainTextFromRichContent(entry.content)
        : '';

    return Dismissible(
      key: Key('diary_${entry.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: colors.red.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(Icons.delete_outline_rounded, color: colors.red, size: 22),
      ),
      confirmDismiss: (_) async {
        HapticHelper.medium();
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: colors.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              l10n.diaryDeleteConfirm,
              style: TextStyle(color: colors.textPrimary, fontSize: 16),
            ),
            content: Text(
              l10n.diaryDeleteConfirmMsg,
              style: TextStyle(color: colors.textSecondary),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(
                  l10n.cancel,
                  style: TextStyle(color: colors.textSecondary),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  l10n.diaryDeleteEntryTitle,
                  style: TextStyle(color: colors.textPrimary),
                ),
              ),
            ],
          ),
        );
        return confirmed ?? false;
      },
      onDismissed: (_) async {
        final deleted = await provider.deleteEntry(entry.id);
        if (!deleted || !context.mounted) return;
        showSuccessNotification(
          l10n.diaryEntryDeleted,
          actionLabel: l10n.undo,
          onAction: () => provider.restoreEntry(entry),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.border.withValues(alpha: 0.15)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openEntry(context, entry),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left: decorative date badge
                Container(
                  constraints: const BoxConstraints(
                    minWidth: 40,
                    minHeight: 48,
                  ),
                  decoration: BoxDecoration(
                    color: (moodColor ?? colors.accent).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${entry.date.day}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: moodTextColor,
                        ),
                      ),
                      Text(
                        DateFormat(
                          'MMM',
                          Localizations.localeOf(context).languageCode,
                        ).format(entry.date).substring(0, 3),
                        style: TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w700,
                          color: moodTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                // Middle: content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title row
                      Row(
                        children: [
                          if (entry.isPinned)
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Icon(
                                Icons.push_pin_rounded,
                                size: 13,
                                color: colors.orange,
                              ),
                            ),
                          Expanded(
                            child: Text(
                              entry.title.isEmpty
                                  ? dateFormat.format(entry.date)
                                  : entry.title,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                                letterSpacing: -0.2,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      // Meta row: mood + rating + time
                      Row(
                        children: [
                          if (hasMood)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _moodEmoji(entry.mood!),
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                  const SizedBox(width: 2),
                                  Container(
                                    width: 3,
                                    height: 3,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: colors.textTertiary.withValues(
                                        alpha: 0.4,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (hasRating)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: _ratingStars(context, entry.rating!),
                            ),
                          Text(
                            FormatPrefs.formatTime(entry.date),
                            style: TextStyle(
                              fontSize: 10,
                              color: colors.textTertiary,
                            ),
                          ),
                          if (entry.tags.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            Container(
                              width: 3,
                              height: 3,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: colors.textTertiary.withValues(
                                  alpha: 0.4,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            ...entry.tags
                                .take(1)
                                .map(
                                  (tag) => Text(
                                    '#$tag',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: colors.accentText,
                                    ),
                                  ),
                                ),
                            if (entry.tags.length > 1)
                              Text(
                                ' +${entry.tags.length - 1}',
                                style: TextStyle(
                                  fontSize: 9,
                                  color: colors.textTertiary,
                                ),
                              ),
                          ],
                        ],
                      ),
                      // Content preview
                      if (hasPreview && previewText.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          previewText,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.textSecondary,
                            height: 1.4,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                // Right: chevron
                Padding(
                  padding: const EdgeInsets.only(left: 4, top: 4),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: colors.textTertiary.withValues(alpha: 0.4),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── EMPTY STATE ──────────────────────────────────────────────

  Widget _buildEmptyState(
    BuildContext context,
    DiaryProvider provider,
    AppLocalizations l10n,
  ) {
    final query = _searchController.text.trim();
    final searching = _searchQuery.isNotEmpty;
    final hasDayFilter = _selectedFilterDay != null;
    return AppSearchEmptyState(
      icon: searching
          ? Icons.search_off_rounded
          : hasDayFilter
          ? Icons.event_note_rounded
          : Icons.auto_stories_rounded,
      title: searching
          ? (query.isEmpty ? l10n.noResults : l10n.noResultsForQuery(query))
          : hasDayFilter
          ? l10n.diaryNoEntriesDay
          : l10n.emptyState,
      message: searching
          ? l10n.financeNoResultsMsg
          : hasDayFilter
          ? l10n.diaryTapToCreate
          : l10n.diaryEmptySubtitle,
      actionLabel: searching ? l10n.clearFilters : l10n.diaryNewEntry,
      actionIcon: searching ? Icons.filter_alt_off_rounded : Icons.add_rounded,
      onAction: searching
          ? () {
              _searchController.clear();
              setState(() => _searchQuery = '');
            }
          : () => _openNewEntry(context),
    );
  }

  // ─── DAY ACTION DIALOG ────────────────────────────────────────

  void _showDayActionDialog(
    BuildContext context,
    DiaryProvider provider,
    DateTime tappedDate,
    AppLocalizations l10n,
  ) {
    final colors = BrainColors.of(context);
    final dayEntries = provider.getEntriesByDate(tappedDate);
    final locale = Localizations.localeOf(context).languageCode;
    final dateStr = DateFormat.yMMMd(locale).format(tappedDate);

    HapticHelper.selection();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header con fecha
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.calendar_today_rounded,
                      size: 18,
                      color: colors.accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dateStr,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                        if (dayEntries.isNotEmpty)
                          Text(
                            '${dayEntries.length} ${dayEntries.length == 1 ? l10n.diaryEntrySingular : l10n.diaryEntryPlural}',
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Lista de entradas existentes
              if (dayEntries.isNotEmpty) ...[
                ...dayEntries
                    .take(5)
                    .map(
                      (entry) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: InkWell(
                          onTap: () {
                            Navigator.pop(ctx);
                            _openEntry(context, entry);
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colors.card,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: colors.border.withValues(alpha: 0.1),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: colors.accent.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Center(
                                    child: entry.mood != null
                                        ? Text(
                                            _moodEmoji(entry.mood!),
                                            style: const TextStyle(
                                              fontSize: 16,
                                            ),
                                          )
                                        : Icon(
                                            Icons.edit_note_rounded,
                                            size: 16,
                                            color: colors.accent,
                                          ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        entry.title.isNotEmpty
                                            ? entry.title
                                            : l10n.untitled,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: colors.textPrimary,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      if (entry.content.isNotEmpty &&
                                          entry.content != '[]' &&
                                          entry.content != '[{"insert":"\\n"}]')
                                        Text(
                                          plainTextFromRichContent(
                                            entry.content,
                                          ),
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: colors.textTertiary,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 16,
                                  color: colors.textTertiary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                if (dayEntries.length > 5)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      l10n.moreItems(dayEntries.length - 5),
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textTertiary,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
              ],
              // Botones de acción
              Row(
                children: [
                  // Crear nueva entrada
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.pushNamed(
                          context,
                          AppRoutes.diaryEntry,
                          arguments: <String, dynamic>{
                            'prefillDate': tappedDate,
                          },
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 12,
                        ),
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_rounded,
                              size: 18,
                              color: colors.accent,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              l10n.diaryNewEntry,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: colors.accentText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (dayEntries.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    // Ver solo este día
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          Navigator.pop(ctx);
                          setState(() {
                            _selectedFilterDay =
                                _selectedFilterDay?.day == tappedDate.day &&
                                    _selectedFilterDay?.month ==
                                        tappedDate.month
                                ? null
                                : tappedDate;
                            _currentPage = 0;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 12,
                          ),
                          decoration: BoxDecoration(
                            color: colors.card,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: colors.border.withValues(alpha: 0.15),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.filter_alt_rounded,
                                size: 18,
                                color: colors.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                l10n.view,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── HELPERS ──────────────────────────────────────────────────

  void _navigatePeriod(DiaryProvider provider, int direction) {
    HapticHelper.selection();
    _currentPage = 0;
    switch (provider.viewMode) {
      case DiaryViewMode.year:
        provider.setSelectedYear(provider.selectedYear + direction);
      case DiaryViewMode.month:
        var newMonth = provider.selectedMonth + direction;
        var newYear = provider.selectedYear;
        if (newMonth > 12) {
          newMonth = 1;
          newYear++;
        } else if (newMonth < 1) {
          newMonth = 12;
          newYear--;
        }
        provider.setSelectedYear(newYear);
        provider.setSelectedMonth(newMonth);
      case DiaryViewMode.week:
        var newWeek = provider.selectedWeek + direction;
        final weeksInYear = _weeksInYear(provider.selectedYear);
        if (newWeek > weeksInYear) {
          newWeek = 1;
          provider.setSelectedYear(provider.selectedYear + 1);
        } else if (newWeek < 1) {
          newWeek = weeksInYear;
          provider.setSelectedYear(provider.selectedYear - 1);
        }
        provider.setSelectedWeek(newWeek);
    }
  }

  int _weeksInYear(int year) {
    final dec31 = DateTime(year, 12, 31);
    final firstDayOfYear = DateTime(year, 1, 1);
    final daysPassed = calendarDaysBetween(firstDayOfYear, dec31);
    return ((daysPassed + firstDayOfYear.weekday - 1) ~/ 7) + 1;
  }

  String _formatDateKey(DateTime date) {
    final locale = Localizations.localeOf(context).languageCode;
    final formatter = DateFormat(
      locale == 'es' ? 'EEEE d \'de\' MMMM' : 'EEEE, MMMM d',
      locale,
    );
    final formatted = formatter.format(date);
    return formatted[0].toUpperCase() + formatted.substring(1);
  }

  void _openNewEntry(BuildContext context) {
    HapticHelper.light();
    Navigator.pushNamed(context, AppRoutes.diaryEntry);
  }

  void _openEntry(BuildContext context, DiaryEntry entry) {
    HapticHelper.light();
    Navigator.pushNamed(context, AppRoutes.diaryEntry, arguments: entry.id);
  }

  Color _moodColor(String mood) {
    switch (mood) {
      case 'happy':
        return const Color(0xFF10B981);
      case 'sad':
        return const Color(0xFF3B82F6);
      case 'angry':
        return const Color(0xFFEF4444);
      case 'love':
        return const Color(0xFFEC4899);
      case 'tired':
        return const Color(0xFF6B7280);
      case 'anxious':
        return const Color(0xFF6366F1);
      case 'grateful':
        return const Color(0xFF8B5CF6);
      case 'excited':
        return const Color(0xFFF59E0B);
      default:
        return const Color(0xFF9CA3AF);
    }
  }

  String _moodEmoji(String mood) {
    switch (mood) {
      case 'happy':
        return '\u{1F60A}';
      case 'sad':
        return '\u{1F622}';
      case 'angry':
        return '\u{1F620}';
      case 'love':
        return '\u{1F970}';
      case 'tired':
        return '\u{1F634}';
      case 'anxious':
        return '\u{1F630}';
      case 'grateful':
        return '\u{1F64F}';
      case 'excited':
        return '\u{1F929}';
      default:
        return '\u{1F610}';
    }
  }

  Widget _ratingStars(BuildContext context, int rating) {
    final colors = BrainColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        return Icon(
          i < rating ? Icons.star_rounded : Icons.star_outline_rounded,
          size: 11,
          color: i < rating
              ? Colors.amber
              : colors.textTertiary.withValues(alpha: 0.3),
        );
      }),
    );
  }

  int _calculateStreak(List<DiaryEntry> entries) {
    if (entries.isEmpty) return 0;
    final dates =
        entries
            .map((e) => DateTime(e.date.year, e.date.month, e.date.day))
            .toSet()
            .toList()
          ..sort((a, b) => b.compareTo(a));
    int streak = 0;
    final today = DateTime.now();
    final normalizedToday = DateTime(today.year, today.month, today.day);
    var checkDate = normalizedToday;
    for (final date in dates) {
      final previous = addCalendarDays(checkDate, -1);
      if (date == checkDate) {
        streak++;
        checkDate = previous;
      } else if (date == previous) {
        streak++;
        checkDate = date;
      } else if (date.isBefore(checkDate)) {
        break;
      }
    }
    return streak;
  }

  String _formatCount(int count) {
    if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}k';
    return count.toString();
  }
}
