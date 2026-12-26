// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0

import 'dart:convert';

import 'package:cryptography/cryptography.dart';

/// Declarative, auditable provenance for SGI.
///
/// This module intentionally contains NO hidden behavior, NO network calls and
/// NO obfuscated logic. It is the legitimate alternative to a "secret
/// cryptographic key buried in the code": a verifiable, human-readable
/// declaration of authorship that survives forks and can be checked by any
/// auditor.
///
/// The fingerprint is computed from canonical authorship facts and is shown in
/// Settings > About > Technical info. A verifier can recompute it offline with
/// `scripts/verify_provenance.py` and compare it to the value published in the
/// GitHub Release notes for a given tag.
abstract final class SgiProvenance {
  SgiProvenance._();

  /// Canonical author identity. Keep in sync with LICENSE, NOTICE, AUTHORS.
  static const String author = 'Sergio Asensio Rodriguez';
  static const String repository = 'https://github.com/Sergiio12/SGI';
  static const String supportEmail = 'sergiioar@protonmail.com';
  static const String licenseId = 'PolyForm-Noncommercial-1.0.0';

  /// Public legal documents hosted in the repository. `HEAD` follows the
  /// default branch without hardcoding master/main.
  static const String privacyPolicyUrl =
      '$repository/blob/HEAD/docs/PRIVACY_POLICY.md';
  static const String privacyPolicyUrlEn =
      '$repository/blob/HEAD/docs/PRIVACY_POLICY_EN.md';
  static const String legalNoticeUrl =
      '$repository/blob/HEAD/docs/LEGAL_NOTICE.md';
  static const String legalNoticeUrlEn =
      '$repository/blob/HEAD/docs/LEGAL_NOTICE_EN.md';
  static const String termsOfUseUrl =
      '$repository/blob/HEAD/docs/EULA_BINARIOS.md';
  static const String termsOfUseUrlEn =
      '$repository/blob/HEAD/docs/EULA_BINARIOS_EN.md';
  static const String copyrightYear = '2026';
  static const String spdxCopyright =
      'SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez';

  /// Short human-readable provenance badge shown in UI when detailed
  /// technical info is not requested.
  static String get badge => '$author · $licenseId · $copyrightYear';

  /// Computes a deterministic SHA-256 fingerprint over the canonical
  /// provenance tuple. This is NOT a secret; it is a commitment.
  ///
  /// Inputs (all public):
  ///   - author (this file)
  ///   - repository
  ///   - licenseId
  ///   - buildCommit (git SHA, injected via --dart-define or overridden for tests)
  ///   - buildVersion (pubspec version)
  static Future<String> fingerprint({
    required String buildCommit,
    required String buildVersion,
  }) async {
    final payload = jsonEncode(<String, String>{
      'author': author,
      'repository': repository,
      'license': licenseId,
      'commit': buildCommit,
      'version': buildVersion,
    });
    final hash = await Sha256().hash(utf8.encode(payload));
    return hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Short 16-hex prefix for compact UI display (first 8 bytes of fingerprint).
  static Future<String> shortFingerprint({
    required String buildCommit,
    required String buildVersion,
  }) async => (await fingerprint(
    buildCommit: buildCommit,
    buildVersion: buildVersion,
  )).substring(0, 16);

  /// Verifies a claimed fingerprint offline. Returns true when [claimed]
  /// matches the recomputed value for the given inputs (constant-time).
  static Future<bool> verify({
    required String claimed,
    required String buildCommit,
    required String buildVersion,
  }) async {
    final expected = await fingerprint(
      buildCommit: buildCommit,
      buildVersion: buildVersion,
    );
    if (claimed.length != expected.length) return false;
    var diff = 0;
    for (var i = 0; i < claimed.length; i++) {
      diff |= claimed.codeUnitAt(i) ^ expected.codeUnitAt(i);
    }
    return diff == 0;
  }
}

/// Build-time constants injected via --dart-define. All have safe fallbacks so
/// debug builds without defines still show provenance (marked "dev").
class BuildProvenance {
  const BuildProvenance._();

  /// Git commit SHA injected at build time. Use `git rev-parse HEAD`.
  static const String commit = String.fromEnvironment(
    'SGI_BUILD_COMMIT',
    defaultValue: 'dev',
  );

  /// Version from pubspec.yaml (or overridden). Shown in About screen.
  static const String version = String.fromEnvironment(
    'SGI_BUILD_VERSION',
    defaultValue: 'dev',
  );

  static bool get isDevBuild => commit == 'dev' || version == 'dev';

  /// Conventional short form (first 7 characters) for display in Settings >
  /// About. A dev build keeps its marker: truncating "dev" would be a lie.
  static String get shortCommit => isDevBuild ? commit : shortenCommit(commit);

  static String shortenCommit(String value) =>
      value.length <= 7 ? value : value.substring(0, 7);
}
