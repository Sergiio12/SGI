// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../config/navigation_tabs.dart';
import '../../config/routes.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/settings/settings.dart';

class PreferencesScreen extends StatelessWidget {
  const PreferencesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = context.watch<SettingsProvider>();

    return SettingsPage(
      title: l10n.settingsHomeLayout,
      children: [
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
