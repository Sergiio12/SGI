// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/settings_provider.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/notification_service_v2.dart';
import '../../widgets/collection_header_visibility.dart';
import '../../widgets/settings/settings.dart';

class BehaviorSettingsScreen extends StatelessWidget {
  const BehaviorSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = context.watch<SettingsProvider>();
    final viewDefaults = _viewDefaults(l10n, settings);
    final sortDefaults = _sortDefaults(l10n, settings);

    return SettingsPage(
      title: l10n.settingsBehavior,
      children: [
        SettingsSectionHeader(title: l10n.settingsInterfaceSection),
        SettingsGroup(
          children: [
            SettingsSwitchTile(
              icon: Icons.restart_alt_rounded,
              title: l10n.settingsResumeLastTab,
              subtitle: l10n.settingsResumeLastTabSubtitle,
              value: settings.resumeLastTab,
              onChanged: settings.setResumeLastTab,
            ),
            SettingsSwitchTile(
              icon: Icons.unfold_less_rounded,
              title: l10n.settingsCompactCollectionHeaders,
              subtitle: l10n.settingsCompactCollectionHeadersSubtitle,
              value: settings.collectionHeadersCollapsed,
              onChanged: (value) {
                collectionHeaderCollapsed.value = value;
                settings.setCollectionHeadersCollapsed(value);
              },
            ),
          ],
        ),
        SettingsSectionHeader(title: l10n.settingsBehavior),
        SettingsGroup(
          children: [
            SettingsSwitchTile(
              icon: Icons.blur_on_rounded,
              title: l10n.settingsShimmer,
              subtitle: l10n.settingsShimmerSubtitle,
              value: settings.shimmerEnabled,
              onChanged: settings.setShimmerEnabled,
            ),
            SettingsSwitchTile(
              icon: Icons.save_outlined,
              title: l10n.settingsNotesAutosave,
              subtitle: l10n.settingsNotesAutosaveSubtitle,
              value: settings.notesAutosaveEnabled,
              onChanged: settings.setNotesAutosaveEnabled,
            ),
            SettingsSwitchTile(
              icon: Icons.check_circle_outline_rounded,
              title: l10n.settingsSuccessMessages,
              subtitle: l10n.settingsSuccessMessagesSubtitle,
              value: settings.showSuccessMessages,
              onChanged: (value) {
                HapticHelper.light();
                settings.setShowSuccessMessages(value);
                // Turning confirmations off releases their reserved inset
                // now, instead of waiting for the current card to expire.
                if (!value) getGlobalNotificationController()?.dismissAll();
              },
            ),
            SettingsDropdownTile(
              icon: Icons.timer_outlined,
              title: l10n.settingsToastDuration,
              subtitle: l10n.settingsToastDurationSubtitle,
              value: '${settings.toastDurationSeconds}',
              options: [
                for (
                  var seconds = BehaviorPreferences.minToastDurationSeconds;
                  seconds <= BehaviorPreferences.maxToastDurationSeconds;
                  seconds++
                )
                  ('$seconds', l10n.settingsSeconds(seconds)),
              ],
              onChanged: (value) =>
                  settings.setToastDurationSeconds(int.tryParse(value) ?? 0),
            ),
          ],
        ),
        SettingsSectionHeader(title: l10n.settingsScreenDefaults),
        SettingsGroup(children: viewDefaults),
        SettingsSectionHeader(title: l10n.sortBy),
        SettingsGroup(children: sortDefaults),
      ],
    );
  }

  List<Widget> _viewDefaults(
    AppLocalizations l10n,
    SettingsProvider settings,
  ) => [
    _defaultTile(
      l10n: l10n,
      settings: settings,
      key: 'tasks_view',
      icon: Icons.checklist_rounded,
      title: l10n.tasks,
    ),
    _defaultTile(
      l10n: l10n,
      settings: settings,
      key: 'notes_view',
      icon: Icons.note_alt_outlined,
      title: l10n.notes,
    ),
    _defaultTile(
      l10n: l10n,
      settings: settings,
      key: 'projects_view',
      icon: Icons.folder_open_outlined,
      title: l10n.projects,
    ),
    _defaultTile(
      l10n: l10n,
      settings: settings,
      key: 'goals_view',
      icon: Icons.flag_outlined,
      title: l10n.goals,
    ),
    _defaultTile(
      l10n: l10n,
      settings: settings,
      key: 'finance_view',
      icon: Icons.account_balance_wallet_outlined,
      title: l10n.financeTitle,
    ),
    _defaultTile(
      l10n: l10n,
      settings: settings,
      key: 'diary_view',
      icon: Icons.menu_book_outlined,
      title: l10n.diary,
    ),
  ];

  List<Widget> _sortDefaults(
    AppLocalizations l10n,
    SettingsProvider settings,
  ) => [
    _defaultTile(
      l10n: l10n,
      settings: settings,
      key: 'tasks_sort',
      icon: Icons.checklist_rounded,
      title: l10n.tasks,
    ),
    _defaultTile(
      l10n: l10n,
      settings: settings,
      key: 'notes_sort',
      icon: Icons.note_alt_outlined,
      title: l10n.notes,
    ),
    _defaultTile(
      l10n: l10n,
      settings: settings,
      key: 'projects_sort',
      icon: Icons.folder_open_outlined,
      title: l10n.projects,
    ),
    _defaultTile(
      l10n: l10n,
      settings: settings,
      key: 'goals_sort',
      icon: Icons.flag_outlined,
      title: l10n.goals,
    ),
  ];

  Widget _defaultTile({
    required AppLocalizations l10n,
    required SettingsProvider settings,
    required String key,
    required IconData icon,
    required String title,
  }) {
    final options = BehaviorPreferences.screenDefaultOptions[key]!;
    final current = settings.screenDefault(key);
    return SettingsDropdownTile(
      icon: icon,
      title: title,
      subtitle: _optionLabel(l10n, key, current),
      value: current,
      options: [
        for (final value in options) (value, _optionLabel(l10n, key, value)),
      ],
      onChanged: (value) => settings.setScreenDefault(key, value),
    );
  }

  static String _optionLabel(AppLocalizations l10n, String key, String value) {
    if (key.endsWith('_view')) {
      switch (value) {
        case 'list':
          return l10n.listView;
        case 'grid':
          return l10n.gridView;
        case 'board':
          return l10n.settingsViewBoard;
        case 'agenda':
          return l10n.agendaView;
        case 'daily':
          return l10n.financeDaily;
        case 'monthly':
          return l10n.financeMonthly;
        case 'yearly':
          return l10n.financeYearly;
        case 'week':
          return l10n.diaryViewWeek;
        case 'month':
          return l10n.diaryViewMonth;
        case 'year':
          return l10n.diaryViewYear;
      }
      return value;
    }
    switch (value) {
      case 'priority':
        return l10n.sortPriority;
      case 'dueDate':
        return l10n.sortDueDate;
      case 'title':
        return l10n.sortTitle;
      case 'updated':
        return l10n.settingsSortUpdated;
      case 'alphabetical':
        return l10n.sortAlphabetical;
    }
    return value;
  }
}
