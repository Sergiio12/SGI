// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
/// Shared policy for portable-backup passphrases.
///
/// Count Unicode code points rather than UTF-16 code units so supplementary
/// characters (such as emoji) cannot satisfy the minimum using half-counts.
class BackupPassphrasePolicy {
  const BackupPassphrasePolicy._();

  static const int minimumCharacters = 12;

  static int characterCount(String passphrase) => passphrase.runes.length;

  static bool meetsMinimum(String passphrase) =>
      characterCount(passphrase) >= minimumCharacters;

  /// Restore does not reapply today's creation minimum: older encrypted
  /// backups may have been created under a different length-counting rule.
  static bool isProvidedForRestore(String? passphrase) =>
      passphrase != null && passphrase.isNotEmpty;
}
