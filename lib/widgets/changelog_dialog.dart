// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../providers/settings_provider.dart';
import '../services/changelog_service.dart';

/// Modal with what the app brought since the version the user had installed.
///
/// The content comes from the commit messages of the release
/// (`scripts/generate_changelog.py`), so the modal never promises anything
/// the commits do not describe. Notes are grouped by category so the release
/// reads as a short product summary instead of a raw commit list.
class ChangelogDialog extends StatelessWidget {
  final List<ChangelogEntry> entries;

  const ChangelogDialog({super.key, required this.entries});

  static const List<String> _categoryOrder = [
    'features',
    'improvements',
    'security',
  ];

  /// Shows the changelog of the builds the user has not seen yet.
  ///
  /// Returns true when the modal was shown. The current build is remembered
  /// even when there is nothing to show: a fresh install must not receive the
  /// whole history of the app the first time it is updated.
  static Future<bool> showIfPending(BuildContext context) async {
    final settings = context.read<SettingsProvider>();
    final lastSeenBuild = settings.lastSeenChangelogBuild;

    final currentBuild = await ChangelogService.currentBuild();
    if (currentBuild <= 0) return false;

    final entries = await ChangelogService.load();
    final pending = ChangelogService.pending(
      entries: entries,
      currentBuild: currentBuild,
      lastSeenBuild: lastSeenBuild,
    );

    await settings.markChangelogSeen(currentBuild);
    if (pending.isEmpty || !context.mounted) return false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => ChangelogDialog(entries: pending),
    );
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final latest = entries.isEmpty ? null : entries.last;
    final latestDate = latest?.date == null
        ? null
        : DateTime.tryParse(latest!.date!);
    final versionLabel = latest == null
        ? ''
        : latestDate == null
        ? l10n.changelogVersion(latest.version)
        : '${l10n.changelogVersion(latest.version)} · ${DateFormat.yMMMd(locale).format(latestDate)}';

    return Dialog(
      backgroundColor: colors.card,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(color: colors.border.withValues(alpha: 0.55)),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 430,
          maxHeight: MediaQuery.sizeOf(context).height * 0.84,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 10, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: colors.accent.withValues(alpha: 0.24),
                      ),
                    ),
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      color: colors.accentText,
                      size: 27,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.changelogTitle,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            color: colors.textPrimary,
                          ),
                        ),
                        if (versionLabel.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colors.accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: colors.accent.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Text(
                              versionLabel,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: colors.accentText,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.close,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      Icons.close_rounded,
                      color: colors.textSecondary,
                      size: 22,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Text(
                l10n.changelogSubtitle,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.45,
                  color: colors.textPrimary,
                ),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = entries.length - 1; i >= 0; i--)
                      _buildEntry(
                        context,
                        entries[i],
                        locale,
                        showVersionHeader: entries.length > 1,
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 16, 16),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  TextButton(
                    onPressed: () => _showTechnicalNotes(context, l10n),
                    style: TextButton.styleFrom(
                      foregroundColor: colors.accentText,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                    ),
                    child: Text(l10n.changelogFullNotes),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.accent,
                      foregroundColor: colors.onAccent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(l10n.changelogGotIt),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEntry(
    BuildContext context,
    ChangelogEntry entry,
    String locale, {
    required bool showVersionHeader,
  }) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final date = entry.date == null ? null : DateTime.tryParse(entry.date!);
    final grouped = <String, List<ChangelogNote>>{};
    for (final note in entry.notes) {
      final category = _categoryOrder.contains(note.category)
          ? note.category
          : 'improvements';
      grouped.putIfAbsent(category, () => <ChangelogNote>[]).add(note);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showVersionHeader) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  l10n.changelogVersion(entry.version),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: colors.accentText,
                  ),
                ),
              ),
              if (date != null) ...[
                const SizedBox(width: 8),
                Text(
                  DateFormat.yMMMd(locale).format(date),
                  style: TextStyle(fontSize: 11, color: colors.textTertiary),
                ),
              ],
            ],
          ),
        ],
        for (final category in _categoryOrder)
          if (grouped[category]?.isNotEmpty == true) ...[
            Padding(
              padding: const EdgeInsets.only(top: 18, bottom: 8),
              child: Row(
                children: [
                  Icon(
                    _categoryIcon(category),
                    size: 19,
                    color: colors.accentText,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      _categoryLabel(l10n, category),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: colors.accentText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            for (final note in grouped[category]!)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      note.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                        color: colors.textPrimary,
                      ),
                    ),
                    if (note.details != null && note.details!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        note.details!,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
      ],
    );
  }

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'features':
        return Icons.auto_awesome_rounded;
      case 'security':
        return Icons.shield_outlined;
      case 'improvements':
      default:
        return Icons.build_rounded;
    }
  }

  String _categoryLabel(AppLocalizations l10n, String category) {
    switch (category) {
      case 'features':
        return l10n.changelogSectionFeatures;
      case 'security':
        return l10n.changelogSectionSecurity;
      case 'improvements':
      default:
        return l10n.changelogSectionImprovements;
    }
  }

  Future<void> _showTechnicalNotes(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final colors = BrainColors.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: colors.card,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: colors.border.withValues(alpha: 0.55)),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 430,
            maxHeight: MediaQuery.sizeOf(context).height * 0.8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 10, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.changelogTechnicalTitle,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.close,
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      icon: Icon(
                        Icons.close_rounded,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  children: [
                    for (var i = entries.length - 1; i >= 0; i--) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 6),
                        child: Text(
                          _entryHeader(entries[i], locale, l10n),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: colors.accentText,
                          ),
                        ),
                      ),
                      for (final note in entries[i].notes) ...[
                        Text(
                          note.title,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                        if (note.details != null &&
                            note.details!.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            note.details!,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.4,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _entryHeader(
    ChangelogEntry entry,
    String locale,
    AppLocalizations l10n,
  ) {
    final date = entry.date == null ? null : DateTime.tryParse(entry.date!);
    final version = l10n.changelogVersion(entry.version);
    if (date == null) return version;
    return '$version · ${DateFormat.yMMMd(locale).format(date)}';
  }
}
