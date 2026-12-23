// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import 'dart:io';

import '../core/provenance.dart';
import '../l10n/app_localizations.dart';

/// Builds a `mailto:` URI with RFC 6068 percent-encoding.
///
/// `Uri(queryParameters:)` uses form encoding, which turns spaces into `+`.
/// Several mail clients show that plus literally, so the subject and body are
/// encoded as components and joined by hand.
Uri buildSupportEmailUri({
  required String to,
  required String subject,
  required String body,
}) {
  final normalizedBody = body.replaceAll('\r\n', '\n');
  return Uri.parse(
    'mailto:$to?subject=${Uri.encodeComponent(subject)}'
    '&body=${Uri.encodeComponent(normalizedBody)}',
  );
}

/// Human-friendly body: the user writes in the blank block and the technical
/// block stays at the bottom.
String buildSupportEmailBody({
  required String greeting,
  required String intro,
  required String placeholder,
  required String diagnosticsTitle,
  required String diagnosticsNote,
  required String diagnostics,
}) => [
  greeting,
  '',
  intro,
  '',
  placeholder,
  '',
  '---',
  diagnosticsTitle,
  diagnosticsNote,
  '',
  diagnostics,
].join('\n');

/// Builds the compact SGI-AUTH-1 code pasted in support emails. The
/// maintainer's private tooling recomputes the provenance fingerprint and
/// checks it against the owner-signed build attestation. It contains only public build metadata (no keys or
/// device identifiers).
String buildSupportAuthCode({
  required String packageName,
  required String version,
  required String buildNumber,
  required String commit,
  required String fingerprint,
  String? platform,
}) {
  final payload = <String, Object>{
    'v': 1,
    'author': SgiProvenance.author,
    'repo': SgiProvenance.repository,
    'license': SgiProvenance.licenseId,
    'package': packageName.trim(),
    'version': version.trim(),
    'build': buildNumber.trim(),
    'commit': commit.trim(),
    'fingerprint': fingerprint.trim().toLowerCase(),
    'platform':
        (platform ??
                '${Platform.operatingSystem} ${Platform.operatingSystemVersion}')
            .trim(),
  };
  final encoded = base64Url
      .encode(utf8.encode(jsonEncode(payload)))
      .replaceAll('=', '');
  return 'SGI-AUTH-1:$encoded';
}

/// Technical footer shared by the About copy action and the support email, so
/// both always describe the same build.
String buildSupportDiagnostics({
  required AppLocalizations l10n,
  required String versionLabel,
  required String buildNumber,
  required String packageName,
  required String fingerprint,
  String authCode = '',
}) => [
  '${l10n.appTitle} $versionLabel',
  '${l10n.aboutBuild}: ${buildNumber.isEmpty ? '—' : buildNumber}',
  '${l10n.aboutPackage}: ${packageName.isEmpty ? '—' : packageName}',
  '${l10n.aboutPlatform}: ${Platform.operatingSystem} '
      '${Platform.operatingSystemVersion}',
  '${l10n.aboutAuthor}: ${SgiProvenance.author}',
  '${l10n.provenanceSourceCommit}: ${BuildProvenance.shortCommit}',
  if (fingerprint.isNotEmpty) '${l10n.provenanceFingerprint}: $fingerprint',
  '${l10n.provenanceLicenseId}: ${SgiProvenance.licenseId}',
  if (authCode.trim().isNotEmpty) authCode.trim(),
].join('\n');

/// A report for an unexpected error. The user's mail app opens the draft with
/// the error description and sanitized stack trace already included.
Uri buildErrorReportEmailUri({
  required AppLocalizations l10n,
  required String reference,
  required String errorType,
  String? errorMessage,
  String? stackTrace,
  Map<String, dynamic>? context,
}) {
  final app = _stringMap(context?['app']);
  final device = _stringMap(context?['device']);
  final version = app['appVersion'];
  final build = app['buildNumber'];
  final packageName = app['packageName'];
  final versionLabel = [
    if (version != null && version.isNotEmpty) 'v$version',
    if (build != null && build.isNotEmpty) '+$build',
    if (packageName != null && packageName.isNotEmpty) ' · $packageName',
  ].join();
  final platform = [
    device['os'],
    device['osVersion'],
  ].whereType<String>().where((part) => part.isNotEmpty).join(' ');

  final body = buildSupportEmailBody(
    greeting: l10n.errorReportEmailGreeting,
    intro: l10n.errorReportEmailIntro,
    placeholder: l10n.errorReportEmailPlaceholder,
    diagnosticsTitle: l10n.errorReportEmailDetailsTitle,
    diagnosticsNote: l10n.aboutEmailDiagnosticsNote,
    diagnostics: [
      l10n.errorReference(reference),
      '${l10n.errorReportEmailErrorType}: $errorType',
      if (errorMessage != null && errorMessage.isNotEmpty)
        '${l10n.errorReportEmailDescription}:\n$errorMessage',
      if (versionLabel.isNotEmpty) '${l10n.errorReportEmailApp}: $versionLabel',
      if (platform.isNotEmpty) '${l10n.errorReportEmailPlatform}: $platform',
      if (stackTrace != null && stackTrace.isNotEmpty)
        '${l10n.errorReportEmailStack}:\n$stackTrace',
    ].join('\n'),
  );
  return buildSupportEmailUri(
    to: SgiProvenance.supportEmail,
    subject: l10n.errorReportEmailSubject(reference),
    body: body,
  );
}

Map<String, dynamic> _stringMap(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};

/// The one "contact the developer" action: a mail draft in the device's mail
/// app, addressed to the author, with the build details at the bottom.
Uri buildDeveloperContactUri({
  required AppLocalizations l10n,
  required String version,
  required String buildNumber,
  required String packageName,
  required String fingerprint,
  String authCode = '',
}) {
  final shortLabel = version.isEmpty ? '—' : 'v$version';
  final versionLabel = version.isEmpty
      ? '—'
      : (buildNumber.isEmpty ? shortLabel : '$shortLabel+$buildNumber');
  return buildSupportEmailUri(
    to: SgiProvenance.supportEmail,
    subject: l10n.aboutEmailSubject(shortLabel),
    body: buildSupportEmailBody(
      greeting: l10n.aboutEmailGreeting,
      intro: l10n.aboutEmailIntro(versionLabel),
      placeholder: l10n.aboutEmailPlaceholder,
      diagnosticsTitle: l10n.aboutEmailDiagnosticsTitle,
      diagnosticsNote: l10n.aboutEmailDiagnosticsNote,
      diagnostics: buildSupportDiagnostics(
        l10n: l10n,
        versionLabel: versionLabel,
        buildNumber: buildNumber,
        packageName: packageName,
        fingerprint: fingerprint,
        authCode: authCode,
      ),
    ),
  );
}
