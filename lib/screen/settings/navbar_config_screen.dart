// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../config/navigation_tabs.dart';
import '../../l10n/app_localizations.dart';
import '../../config/design/tokens.dart';
import '../../providers/settings_provider.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/notification_service_v2.dart';
import '../../widgets/fixed_messages.dart';
import '../../widgets/settings/settings.dart';

class NavbarConfigScreen extends StatefulWidget {
  const NavbarConfigScreen({super.key});

  @override
  State<NavbarConfigScreen> createState() => _NavbarConfigScreenState();
}

class _NavbarConfigScreenState extends State<NavbarConfigScreen> {
  late List<String> _activeTabs;
  late List<String> _availableTabs;
  bool _hasChanges = false;
  bool _hintDismissed = false;

  /// Icon and fixed/unremovable flag per tab. Labels are resolved through
  /// [AppNavTabs] so they stay localized and in sync with the rest of the app.
  static final Map<String, _TabInfo> _tabInfo = {
    for (final tab in AppNavTabs.all)
      tab.id: _TabInfo(tab.icon, tab.id == 'dashboard'),
  };

  static String _labelFor(BuildContext context, String tabId) =>
      AppNavTabs.byId(tabId).label(AppLocalizations.of(context));

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider>();
    _activeTabs = List.from(settings.navbarTabOrder);
    _availableTabs = AppearanceSettings.allAvailableTabs
        .where((t) => !_activeTabs.contains(t))
        .toList();
  }

  void _save() {
    if (!_hasChanges) return;
    context.read<SettingsProvider>().setNavbarTabOrder(_activeTabs);
    setState(() => _hasChanges = false);
    showSuccessNotification(AppLocalizations.of(context).navbarLayoutSaved);
  }

  Future<bool> _confirmDiscard() async {
    final colors = BrainColors.of(context);
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.card,
        title: Text(AppLocalizations.of(ctx).discardTitle),
        content: Text(AppLocalizations.of(ctx).discardContent),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.of(ctx).cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: colors.red,
              foregroundColor: BrainColors.readableOn(colors.red),
            ),
            child: Text(AppLocalizations.of(ctx).discard),
          ),
        ],
      ),
    );
    return result == true;
  }

  void _reset() {
    final settings = context.read<SettingsProvider>();
    settings.resetNavbarDefaults();
    setState(() {
      _activeTabs = List.from(AppearanceSettings.defaultNavbarTabOrder);
      _availableTabs = AppearanceSettings.allAvailableTabs
          .where((t) => !_activeTabs.contains(t))
          .toList();
      _hasChanges = false;
    });
    showSuccessNotification(AppLocalizations.of(context).navbarLayoutRestored);
  }

  void _addTab(String tab) {
    if (_activeTabs.length >= AppearanceSettings.maxNavbarTabs) return;
    setState(() {
      _activeTabs.add(tab);
      _availableTabs.remove(tab);
      _hasChanges = true;
    });
    HapticHelper.selection();
  }

  void _removeTab(String tab) {
    if (tab == 'dashboard') return;
    setState(() {
      _activeTabs.remove(tab);
      _availableTabs.add(tab);
      _availableTabs.sort(
        (a, b) => AppearanceSettings.allAvailableTabs
            .indexOf(a)
            .compareTo(AppearanceSettings.allAvailableTabs.indexOf(b)),
      );
      _hasChanges = true;
    });
    HapticHelper.selection();
  }

  void _onReorder(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex--;
    final item = _activeTabs.removeAt(oldIndex);
    _activeTabs.insert(newIndex, item);
    _hasChanges = true;
    HapticHelper.selection();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final maxed = _activeTabs.length >= AppearanceSettings.maxNavbarTabs;

    return PopScope(
      canPop: !_hasChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await _confirmDiscard();
        if (discard && context.mounted) Navigator.pop(context);
      },
      child: SettingsPage(
        title: AppLocalizations.of(context).navbarLayoutTitle,
        bottomBar: _hasChanges
            ? SettingsBottomBar(
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _save,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          BrainRadius.scale(12),
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: Text(AppLocalizations.of(context).saveChanges),
                  ),
                ),
              )
            : null,
        children: _buildBodyChildren(context, colors, maxed),
      ),
    );
  }

  List<Widget> _buildBodyChildren(
    BuildContext context,
    BrainColors colors,
    bool maxed,
  ) {
    final settings = context.watch<SettingsProvider>();
    final enabled = settings.navbarEnabled;

    return [
      FixedMessageStack(
        messages: [
          if (!_hintDismissed)
            FixedMessage(
              type: NotificationType.info,
              title: AppLocalizations.of(context).notificationTypeInfo,
              message: AppLocalizations.of(context).navbarDragHint(
                AppearanceSettings.minNavbarTabs,
                AppearanceSettings.maxNavbarTabs,
              ),
              onClose: () => setState(() => _hintDismissed = true),
            ),
        ],
      ),
      const SizedBox(height: 4),
      SettingsGroup(
        children: [
          SettingsSwitchTile(
            icon: Icons.visibility_rounded,
            title: AppLocalizations.of(context).showNavbar,
            subtitle: enabled
                ? AppLocalizations.of(context).navbarVisible
                : AppLocalizations.of(context).navbarHidden,
            value: enabled,
            onChanged: (v) =>
                context.read<SettingsProvider>().setNavbarEnabled(v),
          ),
        ],
      ),
      if (enabled) ...[
        SettingsRadioGroupTile(
          icon: Icons.label_outline_rounded,
          title: AppLocalizations.of(context).navbarLabelsTitle,
          options: [
            (
              'always',
              AppLocalizations.of(context).navbarLabelsAlways,
              Icons.label_outline_rounded,
            ),
            (
              'selected',
              AppLocalizations.of(context).navbarLabelsSelected,
              Icons.label_important_outline_rounded,
            ),
            (
              'never',
              AppLocalizations.of(context).navbarLabelsNever,
              Icons.label_off_outlined,
            ),
          ],
          selectedValue: settings.navbarLabelsMode,
          onChanged: settings.setNavbarLabelsMode,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  AppLocalizations.of(context)
                      .navbarMainSection(
                        _activeTabs.length,
                        AppearanceSettings.minNavbarTabs,
                        AppearanceSettings.maxNavbarTabs,
                      )
                      .toUpperCase(),
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    height: 1.2,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (_hasChanges)
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceVariant,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    AppLocalizations.of(context).diaryUnsaved.toUpperCase(),
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (_activeTabs.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
            child: Center(
              child: Text(
                AppLocalizations.of(context).navbarNoItemsMsg,
                style: TextStyle(color: colors.textTertiary),
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: _activeTabs.length,
            onReorder: _onReorder,
            buildDefaultDragHandles: false,
            proxyDecorator: (child, index, animation) => Material(
              elevation: 2,
              borderRadius: BorderRadius.circular(12),
              child: child,
            ),
            itemBuilder: (context, index) {
              final tab = _activeTabs[index];
              final info = _tabInfo[tab]!;
              final isDashboard = tab == 'dashboard';
              final canRemove =
                  !isDashboard &&
                  _activeTabs.length > AppearanceSettings.minNavbarTabs;
              return _TabItem(
                key: ValueKey(tab),
                index: index,
                tab: tab,
                info: info,
                label: _labelFor(context, tab),
                isDashboard: isDashboard,
                canRemove: canRemove,
                onRemove: canRemove ? () => _removeTab(tab) : null,
              );
            },
          ),
        if (_availableTabs.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              AppLocalizations.of(context).availableLabel.toUpperCase(),
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                height: 1.2,
              ),
            ),
          ),
          SizedBox(
            height: MediaQuery.textScalerOf(
              context,
            ).scale(56).clamp(56, 96).toDouble(),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _availableTabs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final tab = _availableTabs[index];
                final info = _tabInfo[tab]!;
                return _AvailableTabChip(
                  tab: tab,
                  info: info,
                  label: _labelFor(context, tab),
                  disabled: maxed,
                  onTap: maxed ? null : () => _addTab(tab),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
      const SizedBox(height: 8),
      SettingsTile(
        icon: Icons.restart_alt_rounded,
        title: AppLocalizations.of(context).resetLayout,
        trailing: const SizedBox.shrink(),
        onTap: _reset,
      ),
    ];
  }
}

class _TabInfo {
  final IconData icon;
  final bool locked;
  const _TabInfo(this.icon, this.locked);
}

class _TabItem extends StatelessWidget {
  final int index;
  final String tab;
  final _TabInfo info;
  final String label;
  final bool isDashboard;
  final bool canRemove;
  final VoidCallback? onRemove;

  const _TabItem({
    required this.index,
    required this.tab,
    required this.info,
    required this.label,
    required this.isDashboard,
    required this.canRemove,
    this.onRemove,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.hairline)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ReorderableDragStartListener(
              index: index,
              child: Icon(
                Icons.drag_handle_rounded,
                color: colors.textTertiary,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            Icon(info.icon, size: 20, color: colors.textSecondary),
          ],
        ),
        title: Text(
          label,
          style: TextStyle(
            color: colors.textPrimary,
            fontWeight: FontWeight.w600,
            fontSize: 14.5,
          ),
        ),
        trailing: isDashboard
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.surfaceVariant,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colors.hairline),
                ),
                child: Text(
                  AppLocalizations.of(context).fixedLabel.toUpperCase(),
                  style: TextStyle(
                    color: colors.textTertiary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
              )
            : IconButton(
                onPressed: onRemove,
                icon: Icon(
                  canRemove
                      ? Icons.remove_circle_outline_rounded
                      : Icons.lock_outline_rounded,
                  color: canRemove
                      ? colors.textSecondary
                      : colors.textTertiary.withValues(alpha: 0.4),
                  size: 22,
                ),
                tooltip: canRemove
                    ? AppLocalizations.of(context).removeLabel
                    : AppLocalizations.of(
                        context,
                      ).navbarMinimumItems(AppearanceSettings.minNavbarTabs),
              ),
      ),
    );
  }
}

class _AvailableTabChip extends StatelessWidget {
  final String tab;
  final _TabInfo info;
  final String label;
  final bool disabled;
  final VoidCallback? onTap;

  const _AvailableTabChip({
    required this.tab,
    required this.info,
    required this.label,
    required this.disabled,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: disabled ? Colors.transparent : colors.surface,
          borderRadius: BorderRadius.circular(BrainRadius.scale(8)),
          border: Border.all(color: colors.hairline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              info.icon,
              size: 16,
              color: disabled ? colors.textTertiary : colors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: disabled ? colors.textTertiary : colors.textSecondary,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
