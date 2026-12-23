// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0

/// Returns [raw] only when it is already an https URL, null otherwise.
///
/// Catalogue covers are parsed from third-party API responses and later stored
/// in user data, where `Image.network`/`CachedNetworkImage` load them as-is.
/// Rejecting anything that is not https at parse time keeps plaintext URLs out
/// of storage. Services whose provider serves the same asset over both schemes
/// keep their own http→https upgrade before calling this.
String? httpsImageUrl(String? raw) =>
    raw != null && raw.startsWith('https://') ? raw : null;
