// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../config/routes.dart';
import '../../core/provenance.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/collection_header_visibility.dart';
import '../../utils/debouncer.dart';
import '../../utils/external_launcher.dart';
import '../../utils/format_prefs.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/notification_service_v2.dart';
import '../../utils/support_email.dart';
import '../../widgets/settings/settings.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _searchController = TextEditingController();
  final _debouncer = Debouncer(delay: const Duration(milliseconds: 200));
  String _searchQuery = '';
  bool _showSearch = false;

  @override
  void dispose() {
    _searchController.dispose();
    _debouncer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = context.watch<SettingsProvider>();
    final colors = BrainColors.of(context);

    final sections = _buildSections(context, l10n, settings);
    final rawQuery = _searchQuery.trim();
    final query = rawQuery.toLowerCase();
    final filtered = query.isEmpty
        ? sections
        : sections
              .map(
                (section) => _SettingSection(
                  title: section.title,
                  subtitle: section.subtitle,
                  items: section.items
                      .where(
                        (item) =>
                            section.title.toLowerCase().contains(query) ||
                            item.title.toLowerCase().contains(query) ||
                            item.subtitle.toLowerCase().contains(query),
                      )
                      .toList(),
                ),
              )
              .where((s) => s.items.isNotEmpty)
              .toList();

    return SettingsPage(
      title: l10n.settings,
      actions: [
        IconButton(
          tooltip: _showSearch ? l10n.clearSearch : l10n.search,
          icon: Icon(
            _showSearch ? Icons.search_off_rounded : Icons.search_rounded,
          ),
          onPressed: () => setState(() {
            _showSearch = !_showSearch;
            if (!_showSearch) {
              _debouncer.cancel();
              _searchQuery = '';
              _searchController.clear();
            }
          }),
        ),
      ],
      top: AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        alignment: Alignment.topCenter,
        child: _showSearch
            ? Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TextField(
                  selectAllOnFocus: false,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => FocusScope.of(context).unfocus(),
                  controller: _searchController,
                  autofocus: true,
                  style: TextStyle(fontSize: 14, color: colors.textPrimary),
                  decoration: InputDecoration(
                    hintText: l10n.settingsSearch,
                    hintStyle: TextStyle(
                      fontSize: 14,
                      color: colors.textTertiary,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: colors.textTertiary,
                    ),
                    suffixIcon: rawQuery.isNotEmpty
                        ? IconButton(
                            icon: Icon(
                              Icons.clear_rounded,
                              size: 18,
                              color: colors.textSecondary,
                            ),
                            tooltip: l10n.clearSearch,
                            onPressed: _clearSearch,
                          )
                        : null,
                    filled: true,
                    fillColor: colors.surface,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        BrainRadius.scale(12),
                      ),
                      borderSide: BorderSide(color: colors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        BrainRadius.scale(12),
                      ),
                      borderSide: BorderSide(color: colors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        BrainRadius.scale(12),
                      ),
                      borderSide: BorderSide(color: colors.accent, width: 1.5),
                    ),
                  ),
                  onChanged: (v) =>
                      _debouncer(() => setState(() => _searchQuery = v)),
                ),
              )
            : const SizedBox.shrink(),
      ),
      children: [
        if (rawQuery.isEmpty) _buildProfileHeader(context, l10n, settings),
        if (rawQuery.isNotEmpty && filtered.isEmpty)
          _buildNoResults(l10n, rawQuery)
        else ...[
          ...filtered.expand(
            (section) => [
              SettingsSectionHeader(
                title: section.title,
                subtitle: section.subtitle,
              ),
              SettingsGroup(
                children: section.items
                    .map(
                      (item) => SettingsTile(
                        icon: item.icon,
                        title: item.title,
                        subtitle: item.subtitle,
                        trailing: item.trailing,
                        onTap: item.onTap,
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  void _clearSearch() {
    _debouncer.cancel();
    setState(() {
      _searchQuery = '';
      _searchController.clear();
    });
  }

  Widget _buildProfileHeader(
    BuildContext context,
    AppLocalizations l10n,
    SettingsProvider settings,
  ) {
    final colors = BrainColors.of(context);
    final displayName = settings.profileName.trim();
    final bio = settings.profileBio.trim();
    final avatar = settings.profileAvatarEmoji.trim().isEmpty
        ? '🧠'
        : settings.profileAvatarEmoji.trim();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.surfaceVariant,
              shape: BoxShape.circle,
              border: Border.all(color: colors.hairline),
            ),
            child: Text(avatar, style: const TextStyle(fontSize: 21)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName.isEmpty ? l10n.appTitle : displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  bio.isEmpty ? l10n.settingsHeroTagline : bio,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoResults(AppLocalizations l10n, String query) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 32),
      child: Column(
        children: [
          Icon(Icons.search_off_rounded, size: 48, color: colors.textTertiary),
          const SizedBox(height: 16),
          Text(
            l10n.settingsNoResults,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.settingsNoResultsFor(query),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: colors.textSecondary),
          ),
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: _clearSearch,
            icon: const Icon(Icons.clear_rounded, size: 16),
            label: Text(l10n.clearSearch),
          ),
        ],
      ),
    );
  }

  List<_SettingSection> _buildSections(
    BuildContext context,
    AppLocalizations l10n,
    SettingsProvider settings,
  ) {
    return [
      _buildAppearanceSection(context, l10n, settings),
      _buildLayoutSection(context, l10n, settings),
      _buildBehaviorSection(context, l10n, settings),
      _buildLanguageSection(context, l10n, settings),
      _buildAccessibilitySection(context, l10n, settings),
      _buildMessagesSection(context, l10n, settings),
      _buildPrivacySection(context, l10n, settings),
      _buildDataSection(context, l10n),
      _buildInfoSection(context, l10n),
    ];
  }

  _SettingSection _buildAppearanceSection(
    BuildContext context,
    AppLocalizations l10n,
    SettingsProvider settings,
  ) {
    return _SettingSection(
      title: l10n.appearance,
      subtitle:
          '${_themeLabel(l10n, settings.themeMode)} · ${settings.fontFamily}',
      items: [
        _SettingItem(
          icon: Icons.palette_outlined,
          title: l10n.appearance,
          subtitle: l10n.settingsAppearanceSubtitle,
          onTap: () => Navigator.pushNamed(context, AppRoutes.appearance),
        ),
      ],
    );
  }

  _SettingSection _buildLayoutSection(
    BuildContext context,
    AppLocalizations l10n,
    SettingsProvider settings,
  ) {
    final hidden = settings.hiddenTabs;
    final total = settings.navbarTabOrder.length;
    final visible = settings.navbarTabOrder
        .where((tab) => !hidden.contains(tab))
        .length;
    return _SettingSection(
      title: l10n.settingsLayout,
      subtitle: l10n.settingsTabsVisibleCount(visible, total),
      items: [
        _SettingItem(
          icon: Icons.dashboard_customize_outlined,
          title: l10n.settingsHomeLayout,
          subtitle: l10n.settingsHomeLayoutSubtitle,
          onTap: () => Navigator.pushNamed(context, AppRoutes.preferences),
        ),
        _SettingItem(
          icon: Icons.drag_indicator,
          title: l10n.navbarLayoutTitle,
          subtitle: settings.navbarEnabled
              ? l10n.navbarVisible
              : l10n.navbarHidden,
          onTap: () => Navigator.pushNamed(context, AppRoutes.navbarConfig),
        ),
        _SettingItem(
          icon: Icons.widgets_outlined,
          title: l10n.widgets,
          subtitle: l10n.settingsWidgetsSubtitle,
          onTap: () => Navigator.pushNamed(context, AppRoutes.widgets),
        ),
      ],
    );
  }

  _SettingSection _buildBehaviorSection(
    BuildContext context,
    AppLocalizations l10n,
    SettingsProvider settings,
  ) {
    return _SettingSection(
      title: l10n.settingsBehavior,
      subtitle:
          '${settings.shimmerEnabled ? l10n.stateOn : l10n.stateOff} · ${l10n.settingsSeconds(settings.toastDurationSeconds)}',
      items: [
        _SettingItem(
          icon: Icons.touch_app_rounded,
          title: l10n.settingsBehavior,
          subtitle: l10n.settingsBehaviorSubtitle,
          onTap: () => Navigator.pushNamed(context, AppRoutes.behavior),
        ),
      ],
    );
  }

  _SettingSection _buildLanguageSection(
    BuildContext context,
    AppLocalizations l10n,
    SettingsProvider settings,
  ) {
    return _SettingSection(
      title: l10n.settingsLanguageRegion,
      subtitle:
          '${settings.languageCode.toUpperCase()} · ${FormatPrefs.datePattern}',
      items: [
        _SettingItem(
          icon: Icons.language_rounded,
          title: l10n.settingsLanguageRegion,
          subtitle: l10n.settingsLanguageRegionSubtitle,
          onTap: () => Navigator.pushNamed(context, AppRoutes.regionalSettings),
        ),
      ],
    );
  }

  _SettingSection _buildAccessibilitySection(
    BuildContext context,
    AppLocalizations l10n,
    SettingsProvider settings,
  ) {
    return _SettingSection(
      title: l10n.settingsAccessibilityInteractions,
      subtitle:
          '${settings.fontScale.toStringAsFixed(1)}x${settings.reduceMotion ? ' · ${l10n.settingsReduceMotion}' : ''}',
      items: [
        _SettingItem(
          icon: Icons.accessibility_new_rounded,
          title: l10n.settingsAccessibilityInteractions,
          subtitle: l10n.settingsAccessibilityInteractionsSubtitle,
          onTap: () =>
              Navigator.pushNamed(context, AppRoutes.accessibilitySettings),
        ),
      ],
    );
  }

  String _themeLabel(AppLocalizations l10n, ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return l10n.themeLight;
      case ThemeMode.dark:
        return l10n.themeDark;
      case ThemeMode.system:
        return l10n.themeSystem;
    }
  }

  _SettingSection _buildMessagesSection(
    BuildContext context,
    AppLocalizations l10n,
    SettingsProvider settings,
  ) {
    return _SettingSection(
      title: l10n.settingsMessages,
      subtitle: l10n.settingsMessagesSubtitle,
      items: [
        _SettingItem(
          icon: Icons.check_circle_outline_rounded,
          title: l10n.settingsSuccessMessages,
          subtitle: l10n.settingsSuccessMessagesSubtitle,
          trailing: Switch(
            value: settings.showSuccessMessages,
            onChanged: (value) => _setShowSuccessMessages(settings, value),
          ),
          onTap: () =>
              _setShowSuccessMessages(settings, !settings.showSuccessMessages),
        ),
        _SettingItem(
          icon: Icons.timer_outlined,
          title: l10n.settingsToastDuration,
          subtitle: l10n.settingsSeconds(settings.toastDurationSeconds),
          onTap: () => Navigator.pushNamed(context, AppRoutes.behavior),
        ),
        _SettingItem(
          icon: Icons.notifications_outlined,
          title: l10n.notifications,
          subtitle: l10n.settingsNotificationsSubtitle,
          onTap: () => Navigator.pushNamed(context, AppRoutes.notifications),
        ),
        _SettingItem(
          icon: Icons.edit_note_rounded,
          title: l10n.notificationContent,
          subtitle: l10n.notificationContentSubtitle,
          onTap: () =>
              Navigator.pushNamed(context, AppRoutes.notificationContent),
        ),
      ],
    );
  }

  _SettingSection _buildPrivacySection(
    BuildContext context,
    AppLocalizations l10n,
    SettingsProvider settings,
  ) {
    return _SettingSection(
      title: l10n.settingsPrivacySecurity,
      subtitle: settings.pinLockEnabled || settings.biometricLockEnabled
          ? l10n.stateOn
          : l10n.stateOff,
      items: [
        _SettingItem(
          icon: Icons.pin_outlined,
          title: l10n.pinLockTitle,
          subtitle: l10n.settingsPrivacySubtitle,
          onTap: () => Navigator.pushNamed(context, AppRoutes.privacy),
        ),
        _SettingItem(
          icon: Icons.verified_user_outlined,
          title: l10n.permissionsTitle,
          subtitle: l10n.permissionsSettingsSubtitle,
          onTap: () => Navigator.pushNamed(context, AppRoutes.permissions),
        ),
      ],
    );
  }

  _SettingSection _buildDataSection(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    return _SettingSection(
      title: l10n.settingsData,
      items: [
        _SettingItem(
          icon: Icons.api_rounded,
          title: l10n.settingsDataSources,
          subtitle: l10n.settingsDataSourcesSubtitle,
          onTap: () => Navigator.pushNamed(context, AppRoutes.dataSources),
        ),
        _SettingItem(
          icon: Icons.cloud_done_outlined,
          title: l10n.dataManagement,
          subtitle: l10n.settingsDataSubtitle,
          onTap: () => Navigator.pushNamed(context, AppRoutes.data),
        ),
      ],
    );
  }

  _SettingSection _buildInfoSection(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final items = <_SettingItem>[
      _SettingItem(
        icon: Icons.mail_outline_rounded,
        title: l10n.contactDeveloper,
        subtitle: l10n.contactDeveloperSubtitle,
        onTap: _contactDeveloper,
      ),
      _SettingItem(
        icon: Icons.info_outline_rounded,
        title: l10n.settingsAbout,
        subtitle: l10n.settingsAboutSubtitle,
        onTap: () => Navigator.pushNamed(context, AppRoutes.about),
      ),
      _SettingItem(
        icon: Icons.settings_backup_restore_rounded,
        title: l10n.settingsResetTitle,
        subtitle: l10n.settingsResetDesc,
        onTap: () => _confirmReset(context),
      ),
    ];

    return _SettingSection(
      title: l10n.settingsInfoSupport,
      subtitle: l10n.settingsInfoSupportSubtitle,
      items: items,
    );
  }

  void _setShowSuccessMessages(SettingsProvider settings, bool value) {
    HapticHelper.light();
    settings.setShowSuccessMessages(value);
    if (!value) getGlobalNotificationController()?.dismissAll();
  }

  void _confirmReset(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.card,
        title: Text(
          l10n.settingsResetTitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: colors.textPrimary),
        ),
        content: Text(
          l10n.settingsResetConfirm,
          style: TextStyle(color: colors.textSecondary, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              l10n.cancel,
              style: TextStyle(color: colors.textSecondary),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: colors.red,
              foregroundColor: BrainColors.readableOn(colors.red),
            ),
            child: Text(l10n.settingsResetTitle),
          ),
        ],
      ),
    );
    if (confirm == true && context.mounted) {
      final s = context.read<SettingsProvider>();
      try {
        await s.resetToDefaults();
        collectionHeaderCollapsed.value = false;
        if (context.mounted) {
          showSuccessNotification(l10n.settingsResetSuccess);
        }
      } catch (_) {
        if (context.mounted) showErrorDialog(l10n.unexpectedError);
      }
    }
  }

  Future<void> _contactDeveloper() async {
    final l10n = AppLocalizations.of(context);
    unawaited(HapticFeedback.lightImpact());

    var version = '';
    var buildNumber = '';
    var packageName = '';
    try {
      final info = await PackageInfo.fromPlatform();
      version = info.version;
      buildNumber = info.buildNumber;
      packageName = info.packageName;
    } catch (_) {
      // The mail still opens; the diagnostics show what could be read.
    }

    final provenanceVersion = BuildProvenance.version != 'dev'
        ? BuildProvenance.version
        : version;
    var fingerprint = '';
    var fullFingerprint = '';
    if (provenanceVersion.isNotEmpty) {
      try {
        fullFingerprint = await SgiProvenance.fingerprint(
          buildCommit: BuildProvenance.commit,
          buildVersion: provenanceVersion,
        );
        fingerprint = fullFingerprint.substring(0, 16);
      } catch (_) {
        // Provenance is informational: a failure must never block the mail.
      }
    }
    final authCode = fullFingerprint.isNotEmpty && packageName.isNotEmpty
        ? buildSupportAuthCode(
            packageName: packageName,
            version: provenanceVersion,
            buildNumber: buildNumber,
            commit: BuildProvenance.commit,
            fingerprint: fullFingerprint,
          )
        : '';

    final uri = buildDeveloperContactUri(
      l10n: l10n,
      version: version,
      buildNumber: buildNumber,
      packageName: packageName,
      fingerprint: fingerprint,
      authCode: authCode,
    );
    try {
      final launched = await launchExternalUri(uri);
      if (!launched && mounted) {
        showErrorDialog(
          l10n.settingsMailLaunchFailed(SgiProvenance.supportEmail),
        );
      }
    } catch (_) {
      if (!mounted) return;
      showErrorDialog(
        l10n.settingsMailLaunchFailed(SgiProvenance.supportEmail),
      );
    }
  }
}

class _SettingSection {
  final String title;
  final String? subtitle;
  final List<_SettingItem> items;
  const _SettingSection({
    required this.title,
    this.subtitle,
    required this.items,
  });
}

class _SettingItem {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  const _SettingItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
  });
}
