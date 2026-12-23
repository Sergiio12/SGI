// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import 'logging.dart';

/// Schemes that may be handed to the OS. Record URLs come from local data and
/// from imported backups, so `file:`, `intent:` and script-capable schemes must
/// never reach the platform launcher.
const Set<String> _allowedExternalSchemes = {'http', 'https', 'mailto'};

@visibleForTesting
bool isAllowedExternalUri(Uri uri) =>
    _allowedExternalSchemes.contains(uri.scheme.toLowerCase());

/// Opens [uri] preferred in the platform app (maps, browser, ...) and falls
/// back to the in-app web view.
///
/// Both attempts are guarded: a platform without a handler must not crash the
/// screen with an unhandled exception. The user is notified when neither
/// target worked. Returns true when the URI was handed to a target.
Future<bool> launchExternalUri(Uri uri) async {
  if (!isAllowedExternalUri(uri)) {
    logWarning('external_launcher.dart - blocked URI scheme ${uri.scheme}');
    return false;
  }
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      return true;
    }
  } catch (e, st) {
    logError('external_launcher.dart - external launch failed', e, st);
  }
  try {
    return await launchUrl(uri, mode: LaunchMode.inAppWebView);
  } catch (e, st) {
    logError('external_launcher.dart - in-app launch failed', e, st);
    return false;
  }
}
