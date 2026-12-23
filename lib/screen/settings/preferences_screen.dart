// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../config/navigation_tabs.dart';
import '../../config/routes.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/settings_provider.dart';
import '../../utils/haptic_helper.dart';
import '../../widgets/settings/settings.dart';

List<(String, String, IconData)> _dashboardVisibilityOptions(
  AppLocalizations l10n,
) => [
  ('moduleOverview', l10n.dashboardModuleOverview, Icons.apps_rounded),
  ('calendar', l10n.dashboardCalendar, Icons.calendar_month_outlined),
  ('timeline', l10n.dashboardTimeline, Icons.view_timeline_outlined),
  ('stats', l10n.dashboardStats, Icons.analytics_outlined),
  ('sparkline', l10n.dashboardSparkline, Icons.show_chart_rounded),
  ('heatmap', l10n.dashboardHeatmap, Icons.grid_view_rounded),
  ('chartDonut', l10n.dashboardTaskStatus, Icons.donut_small_outlined),
  ('chartBar', l10n.dashboardWeeklyActivity, Icons.bar_chart_rounded),
  ('overdue', l10n.dashboardOverdue, Icons.warning_amber_rounded),
  ('recentNotes', l10n.dashboardRecentNotes, Icons.notes_rounded),
];

class PreferencesScreen extends StatelessWidget {
  const PreferencesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = context.watch<SettingsProvider>();
    final dashboardOptions = _dashboardVisibilityOptions(l10n);

    return SettingsPage(
      title: l10n.settingsHomeLayout,
      children: [
        SettingsSectionHeader(title: l10n.preferencesDashboardSection),
        SettingsGroup(
          children: [
            for (final option in dashboardOptions)
              SettingsSwitchTile(
                icon: option.$3,
                title: option.$2,
                subtitle: l10n.preferencesDashboardVisibilityHint,
                value: settings.isDashboardSectionVisible(option.$1),
                onChanged: (visible) =>
                    settings.setDashboardSectionVisibility(option.$1, visible),
              ),
            SettingsTile(
              icon: Icons.swap_vert_rounded,
              title: l10n.preferencesDashboardOrderTitle,
              subtitle: l10n.preferencesDashboardOrderSubtitle,
              onTap: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                backgroundColor: BrainColors.of(context).surface,
                builder: (_) => _DashboardSectionOrderSheet(
                  settings: settings,
                  options: dashboardOptions,
                ),
              ),
            ),
          ],
        ),
        SettingsSectionHeader(title: l10n.preferencesNavigationSection),
        SettingsGroup(
          children: [
            SettingsTile(
              icon: Icons.dashboard_customize_rounded,
              title: l10n.preferencesNavbarLayout,
              subtitle: settings.navbarEnabled
                  ? l10n.preferencesNavbarItemsCount(
                      settings.navbarTabOrder.length,
                    )
                  : l10n.preferencesNavbarHidden,
              onTap: () => Navigator.pushNamed(context, AppRoutes.navbarConfig),
            ),
            SettingsDropdownTile(
              icon: Icons.home_outlined,
              title: l10n.preferencesStartScreen,
              subtitle: l10n.preferencesStartScreenHint,
              value: settings.landingTabId,
              options: [
                for (final tab in AppNavTabs.all) (tab.id, tab.label(l10n)),
              ],
              onChanged: settings.setLandingTabId,
            ),
            SettingsTile(
              icon: Icons.view_sidebar_outlined,
              title: l10n.preferencesSidebarVisibility,
              subtitle: l10n.preferencesSidebarVisibilityHint,
              onTap: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                backgroundColor: BrainColors.of(context).surface,
                builder: (_) => const _SidebarVisibilitySheet(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DashboardSectionOrderSheet extends StatefulWidget {
  final SettingsProvider settings;
  final List<(String, String, IconData)> options;

  const _DashboardSectionOrderSheet({
    required this.settings,
    required this.options,
  });

  @override
  State<_DashboardSectionOrderSheet> createState() =>
      _DashboardSectionOrderSheetState();
}

class _DashboardSectionOrderSheetState
    extends State<_DashboardSectionOrderSheet> {
  late List<String> _order;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _order = List.from(widget.settings.dashboardSectionOrder);
  }

  void _onReorder(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex--;
    setState(() {
      final section = _order.removeAt(oldIndex);
      _order.insert(newIndex, section);
    });
    HapticHelper.selection();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await widget.settings.setDashboardSectionOrder(_order);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final optionById = {for (final option in widget.options) option.$1: option};

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.78,
      child: SettingsSheet(
        title: l10n.preferencesDashboardOrderTitle,
        subtitle: l10n.preferencesDashboardOrderSubtitle,
        expand: true,
        actions: [
          IconButton(
            tooltip: l10n.restore,
            onPressed: _saving
                ? null
                : () => setState(
                    () => _order = List.from(
                      AppearanceSettings.defaultDashboardSectionOrder,
                    ),
                  ),
            icon: const Icon(Icons.restart_alt_rounded),
          ),
          const Spacer(),
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check_rounded),
            label: Text(l10n.save),
          ),
        ],
        child: ReorderableListView.builder(
          padding: EdgeInsets.zero,
          itemCount: _order.length,
          onReorder: _onReorder,
          buildDefaultDragHandles: false,
          proxyDecorator: (child, index, animation) => Material(
            color: colors.cardElevated,
            borderRadius: BorderRadius.circular(14),
            elevation: 3,
            child: child,
          ),
          itemBuilder: (context, index) {
            final sectionId = _order[index];
            final option = optionById[sectionId]!;
            return Container(
              key: ValueKey(sectionId),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: colors.hairline)),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                leading: Icon(option.$3, color: colors.textSecondary),
                title: Text(
                  option.$2,
                  style: TextStyle(color: colors.textPrimary),
                ),
                trailing: ReorderableDragStartListener(
                  index: index,
                  child: Icon(
                    Icons.drag_handle_rounded,
                    color: colors.textTertiary,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SidebarVisibilitySheet extends StatelessWidget {
  const _SidebarVisibilitySheet();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = context.watch<SettingsProvider>();
    final hidden = settings.hiddenTabs.toSet();

    return SettingsSheet(
      title: l10n.preferencesSidebarVisibility,
      subtitle: l10n.preferencesSidebarVisibilityHint,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.close),
        ),
      ],
      child: SingleChildScrollView(
        child: SettingsGroup(
          children: [
            for (final tab in AppNavTabs.all)
              SettingsSwitchTile(
                icon: tab.icon,
                title: tab.label(l10n),
                subtitle: hidden.contains(tab.id)
                    ? l10n.stateOff
                    : l10n.stateOn,
                value: !hidden.contains(tab.id),
                onChanged: (visible) {
                  final next = List<String>.from(settings.hiddenTabs);
                  if (visible) {
                    next.remove(tab.id);
                  } else if (!next.contains(tab.id)) {
                    next.add(tab.id);
                  }
                  settings.setHiddenTabs(next);
                },
              ),
          ],
        ),
      ),
    );
  }
}
