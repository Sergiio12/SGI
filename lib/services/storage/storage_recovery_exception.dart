// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
/// Signals that stored data could not be authenticated or parsed safely and
/// should be recovered from a trusted portable backup rather than reset.
class StorageRecoveryRequiredException implements Exception {
  const StorageRecoveryRequiredException(
    this.message, {
    this.cause,
    this.path,
  });

  final String message;
  final Object? cause;
  final String? path;

  @override
  String toString() {
    final location = path == null ? '' : ' ($path)';
    final details = cause == null ? '' : ': $cause';
    return '$message$location$details';
  }
}
