// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../config/routes.dart';
import '../../core/provenance.dart';
import '../../l10n/app_localizations.dart';
import '../../utils/external_launcher.dart';
import '../../utils/notification_service_v2.dart';
import '../../utils/support_email.dart';
import '../../widgets/settings/settings.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  String _version = '';
  String _buildNumber = '';
  String _packageName = '';
  bool _loadingVersion = true;
  String _fingerprint = '';
  String _fullFingerprint = '';
  String _provenanceVersion = '';
  bool _technicalExpanded = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPackageInfo());
  }

  Future<void> _loadPackageInfo() async {
    String version = '';
    try {
      final info = await PackageInfo.fromPlatform();
      version = info.version;
      if (mounted) {
        setState(() {
          _version = info.version;
          _buildNumber = info.buildNumber;
          _packageName = info.packageName;
          _loadingVersion = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingVersion = false);
    }

    // Release builds inject the pubspec version; the provenance fingerprint
    // must use that value or it will not match scripts/verify_provenance.py.
    final provenanceVersion = BuildProvenance.version != 'dev'
        ? BuildProvenance.version
        : version;
    if (provenanceVersion.isNotEmpty) {
      await _loadProvenance(version: provenanceVersion);
    }
  }

  /// Computes the public authorship fingerprint locally. No network, no device
  /// identifiers: the same value can be recomputed by anyone with
  /// `python3 scripts/verify_provenance.py`.
  Future<void> _loadProvenance({required String version}) async {
    try {
      final full = await SgiProvenance.fingerprint(
        buildCommit: BuildProvenance.commit,
        buildVersion: version,
      );
      if (mounted) {
        setState(() {
          _provenanceVersion = version;
          _fullFingerprint = full;
          _fingerprint = full.substring(0, 16);
        });
      }
    } catch (_) {
      // Provenance is informational: a failure must never break the screen.
    }
  }

  String get _shortVersion {
    if (_loadingVersion) return '…';
    return _version.isEmpty ? '—' : 'v$_version';
  }

  String _versionLabel(AppLocalizations l10n) {
    if (_loadingVersion) return l10n.loading;
    if (_version.isEmpty) return '—';
    return _buildNumber.isEmpty ? 'v$_version' : 'v$_version+$_buildNumber';
  }

  String get _platformName {
    switch (Platform.operatingSystem) {
      case 'android':
        return 'Android';
      case 'ios':
        return 'iOS';
      case 'macos':
        return 'macOS';
      case 'windows':
        return 'Windows';
      case 'linux':
        return 'Linux';
      default:
        return Platform.operatingSystem;
    }
  }

  String _diagnostics(AppLocalizations l10n) {
    final authCode =
        _fullFingerprint.isNotEmpty &&
            _packageName.isNotEmpty &&
            _provenanceVersion.isNotEmpty
        ? buildSupportAuthCode(
            packageName: _packageName,
            version: _provenanceVersion,
            buildNumber: _buildNumber,
            commit: BuildProvenance.commit,
            fingerprint: _fullFingerprint,
          )
        : '';
    return buildSupportDiagnostics(
      l10n: l10n,
      versionLabel: _versionLabel(l10n),
      buildNumber: _buildNumber,
      packageName: _packageName,
      fingerprint: _fingerprint,
      authCode: authCode,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final trailingStyle = TextStyle(
      fontSize: 13.5,
      color: colors.textSecondary,
    );

    return SettingsPage(
      title: l10n.settingsAbout,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 2),
          child: Text(
            l10n.settingsAboutDesc,
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: colors.textSecondary,
            ),
          ),
        ),
        SettingsSectionHeader(title: l10n.informationSection),
        SettingsGroup(
          children: [
            SettingsTile(
              icon: Icons.sell_outlined,
              title: l10n.version,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _shortVersion,
                    style: trailingStyle.copyWith(fontWeight: FontWeight.w600),
                  ),
                  if (!_loadingVersion && _version.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Icon(
                      Icons.copy_rounded,
                      size: 15,
                      color: colors.textTertiary,
                    ),
                  ],
                ],
              ),
              onTap: _version.isEmpty
                  ? null
                  : () => unawaited(_copyValue(_versionLabel(l10n))),
            ),
            SettingsTile(
              icon: Icons.devices_outlined,
              title: l10n.aboutPlatform,
              trailing: Text(_platformName, style: trailingStyle),
            ),
          ],
        ),
        SettingsSectionHeader(title: l10n.provenanceSection),
        _TechnicalCard(
          expanded: _technicalExpanded,
          onToggle: () =>
              setState(() => _technicalExpanded = !_technicalExpanded),
          onCopy: () => unawaited(_copyValue(_diagnostics(l10n))),
          title: l10n.aboutTechnicalDetails,
          subtitle: l10n.aboutCopyDetailsSubtitle,
          verifyHint: l10n.provenanceVerifyHint,
          rows: [
            _TechnicalRow(label: l10n.aboutAuthor, value: SgiProvenance.author),
            _TechnicalRow(
              label: l10n.aboutBuild,
              value: _buildNumber.isEmpty ? '—' : _buildNumber,
            ),
            _TechnicalRow(
              label: l10n.aboutPackage,
              value: _packageName.isEmpty ? '—' : _packageName,
            ),
            _TechnicalRow(
              label: l10n.aboutPlatform,
              value:
                  '${Platform.operatingSystem} '
                  '${Platform.operatingSystemVersion}',
            ),
            _TechnicalRow(
              label: l10n.provenanceSourceCommit,
              value: BuildProvenance.isDevBuild
                  ? l10n.provenanceDevBuild
                  : BuildProvenance.commit,
            ),
            _TechnicalRow(
              label: l10n.provenanceFingerprint,
              value: _fingerprint.isEmpty ? '—' : _fingerprint,
            ),
            _TechnicalRow(
              label: l10n.provenanceLicenseId,
              value: SgiProvenance.licenseId,
            ),
          ],
        ),
        SettingsSectionHeader(title: l10n.aboutProjectSection),
        SettingsGroup(
          children: [
            SettingsTile(
              icon: Icons.description_outlined,
              title: l10n.aboutViewLicense,
              subtitle: SgiProvenance.licenseId,
              onTap: () => Navigator.pushNamed(context, AppRoutes.license),
            ),
            SettingsTile(
              icon: Icons.code_rounded,
              title: l10n.aboutViewSource,
              subtitle: SgiProvenance.repository,
              trailing: Icon(
                Icons.open_in_new_rounded,
                size: 18,
                color: colors.textTertiary,
              ),
              onTap: () =>
                  unawaited(_openLink(Uri.parse(SgiProvenance.repository))),
            ),
          ],
        ),
        SettingsSectionHeader(title: l10n.legalSection),
        SettingsGroup(
          children: [
            SettingsTile(
              icon: Icons.privacy_tip_outlined,
              title: l10n.privacyPolicy,
              subtitle: l10n.privacyPolicySubtitle,
              onTap: () =>
                  Navigator.pushNamed(context, AppRoutes.privacyPolicy),
            ),
            SettingsTile(
              icon: Icons.gavel_rounded,
              title: l10n.legalNotice,
              subtitle: l10n.legalNoticeSubtitle,
              onTap: () => Navigator.pushNamed(context, AppRoutes.legalNotice),
            ),
            SettingsTile(
              icon: Icons.article_outlined,
              title: l10n.termsOfUse,
              subtitle: l10n.termsOfUseSubtitle,
              onTap: () => Navigator.pushNamed(context, AppRoutes.termsOfUse),
            ),
          ],
        ),
        SettingsSectionHeader(title: l10n.acknowledgementsSection),
        SettingsGroup(
          children: [
            SettingsTile(
              icon: Icons.workspace_premium_outlined,
              title: l10n.openSourceLicenses,
              subtitle: l10n.openSourceLicensesSubtitle,
              onTap: () => Navigator.pushNamed(context, AppRoutes.licenses),
            ),
          ],
        ),
        const SizedBox(height: 28),
      ],
    );
  }

  Future<void> _copyValue(String value) async {
    unawaited(HapticFeedback.lightImpact());
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    showSuccessNotification(l10n.contentCopiedToClipboard);
  }

  Future<void> _openLink(Uri uri) async {
    unawaited(HapticFeedback.lightImpact());
    try {
      final launched = await launchExternalUri(uri);
      if (!launched && mounted) {
        final l10n = AppLocalizations.of(context);
        showErrorDialog(l10n.aboutLinkFailed);
      }
    } catch (_) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showErrorDialog(l10n.aboutLinkFailed);
    }
  }
}

class _TechnicalCard extends StatelessWidget {
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback onCopy;
  final String title;
  final String subtitle;
  final String verifyHint;
  final List<_TechnicalRow> rows;

  const _TechnicalCard({
    required this.expanded,
    required this.onToggle,
    required this.onCopy,
    required this.title,
    required this.subtitle,
    required this.verifyHint,
    required this.rows,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 210);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
      child: Material(
        color: colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
          side: BorderSide(color: colors.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            Semantics(
              button: true,
              expanded: expanded,
              child: InkWell(
                onTap: onToggle,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
                  child: Row(
                    children: [
                      Icon(
                        Icons.fingerprint_outlined,
                        size: 20,
                        color: colors.textSecondary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: colors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.35,
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: expanded ? 0.5 : 0,
                        duration: duration,
                        curve: Curves.easeOutCubic,
                        child: Icon(
                          Icons.expand_more_rounded,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: duration,
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: expanded
                  ? Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Divider(height: 1, color: colors.hairline),
                        ),
                        const SizedBox(height: 4),
                        for (final row in rows) row,
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: Icon(
                                  Icons.terminal_rounded,
                                  size: 14,
                                  color: colors.textTertiary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  verifyHint,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.4,
                                    color: colors.textTertiary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Tooltip(
                              message: l10n.aboutCopyDetails,
                              child: OutlinedButton.icon(
                                onPressed: onCopy,
                                icon: const Icon(
                                  Icons.copy_all_rounded,
                                  size: 17,
                                ),
                                label: Text(l10n.copyLabel),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: colors.textPrimary,
                                  side: BorderSide(color: colors.border),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  textStyle: Theme.of(context)
                                      .textTheme
                                      .labelLarge
                                      ?.copyWith(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

class _TechnicalRow extends StatelessWidget {
  final String label;
  final String value;

  const _TechnicalRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color: colors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color: colors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
