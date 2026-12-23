// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../providers/settings_provider.dart';
import '../services/app_update_service.dart';
import '../services/changelog_service.dart';
import '../utils/external_launcher.dart';
import '../utils/logging.dart';
import '../utils/notification_service_v2.dart';

/// Tells the user about a `#MAJOR` change pushed after their installed build.
///
/// The same notice can be silenced for good from this modal or from
/// Ajustes > Notificaciones.
class AppUpdateDialog extends StatelessWidget {
  final AppUpdateAnnouncement announcement;

  const AppUpdateDialog({super.key, required this.announcement});

  /// Prevents the startup check and a fast resume from opening two modals.
  static bool _checking = false;

  /// Shows the notice when one is due.
  ///
  /// Returns true when a modal was shown. The result is persisted before the
  /// method returns so a dismissal survives an immediate app close.
  static Future<bool> showIfPending(BuildContext context) {
    if (_checking) return Future<bool>.value(false);
    _checking = true;
    return _showIfPending(context).whenComplete(() => _checking = false);
  }

  static Future<bool> _showIfPending(BuildContext context) async {
    final settings = context.read<SettingsProvider>();
    if (!settings.appUpdateAlertsEnabled) return false;

    final now = DateTime.now().toUtc();
    if (!AppUpdateService.isCheckDue(settings.lastAppUpdateCheckAt, now)) {
      return false;
    }

    // Without a usable build number there is no way to know whether a commit
    // is already part of this install. Skip the network request: this also
    // keeps widget tests, which have no package info, off the public API.
    final installedBuild = await ChangelogService.currentBuild();
    if (installedBuild <= 0 || !context.mounted) return false;

    // Record the attempt even when the request fails: a device without
    // network must not retry on every resume.
    await settings.markAppUpdateChecked(now);

    final announcement = await AppUpdateService.fetchLatestMajor(
      minSerial: settings.lastAppUpdateSerial,
      channelBaseUrl: settings.officialChannelBaseUrl,
    );
    if (announcement?.serial != null) {
      await settings.markAppUpdateSerial(announcement!.serial!);
    }
    if (!context.mounted ||
        !settings.appUpdateAlertsEnabled ||
        announcement == null) {
      return false;
    }
    if (!AppUpdateService.shouldOffer(
      announcement: announcement,
      installedBuild: installedBuild,
      lastSeenSha: settings.lastSeenAppUpdateSha,
    )) {
      return false;
    }
    if (!context.mounted) return false;
    // A screen pushed while the request was in flight is more important than
    // an informational notice; the next launch retries.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;

    final disabled = await showDialog<bool>(
      context: context,
      builder: (_) => AppUpdateDialog(announcement: announcement),
    );
    await settings.markAppUpdateSeen(announcement.sha);
    if (disabled == true) {
      await settings.setAppUpdateAlertsEnabled(false);
    }
    try {
      await settings.flush();
    } catch (error, stack) {
      // The notice was already marked in memory; the lifecycle flush retries
      // and the next launch would show the same commit at worst.
      AppLogger().error(
        'AppUpdateDialog: could not persist the announcement state',
        category: LogCategory.provider,
        zone: LogZone.settings,
        error: error,
        stack: stack,
      );
    }
    return true;
  }

  Future<void> _openOnGitHub(BuildContext context) async {
    final launched = await launchExternalUri(announcement.url);
    if (!context.mounted) return;
    if (!launched) {
      showErrorDialog(AppLocalizations.of(context).errorOccurred);
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);

    return AlertDialog(
      backgroundColor: colors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 8, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      actionsPadding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
      title: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colors.accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.accent.withValues(alpha: 0.24)),
            ),
            child: Icon(
              Icons.campaign_rounded,
              color: colors.accentText,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l10n.appUpdateDialogTitle,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: colors.textPrimary,
              ),
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            tooltip: l10n.close,
            icon: Icon(Icons.close_rounded, color: colors.textTertiary),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 420),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.appUpdateDialogMessage,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.surface.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: colors.hairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      announcement.title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                        color: colors.textPrimary,
                      ),
                    ),
                    if (announcement.details != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        announcement.details!,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.appUpdateSettingsHint,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.4,
                  color: colors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.appUpdateDisable),
        ),
        FilledButton.icon(
          onPressed: () => _openOnGitHub(context),
          icon: const Icon(Icons.open_in_new_rounded, size: 18),
          label: Text(l10n.appUpdateViewChanges),
        ),
      ],
    );
  }
}
