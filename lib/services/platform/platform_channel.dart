// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Thin bridge for the Android behaviours that Flutter cannot express on its
/// own: FLAG_SECURE, the app's notification settings screen and opening a
/// verified update download through a FileProvider content URI.
abstract final class PlatformChannel {
  static const MethodChannel _channel = MethodChannel('es.sgi.system/platform');

  /// A platform bridge is best effort. If the native side never answers (a
  /// recreated window, an OEM build without the handler or a blocked platform
  /// thread), startup must not stay on the splash forever.
  static const Duration _bridgeTimeout = Duration(seconds: 2);
  static const Duration _verifyTimeout = Duration(seconds: 15);

  static bool get _isAndroid => Platform.isAndroid;

  /// Sets or clears `WindowManager.LayoutParams.FLAG_SECURE`.
  ///
  /// Returns true only when the native window accepted the flag, so callers
  /// can retry after a failed or recreated window instead of caching success.
  static Future<bool> setSecureFlag(bool enabled) async {
    if (!_isAndroid) return false;
    try {
      await _channel
          .invokeMethod<void>('setSecureFlag', enabled)
          .timeout(_bridgeTimeout);
      return true;
    } catch (_) {
      // A missing native handler must not stop the app; the Flutter cover is
      // still the fallback on platforms without this bridge.
      return false;
    }
  }

  static Future<void> openNotificationSettings() async {
    if (!_isAndroid) return;
    try {
      await _channel
          .invokeMethod<void>('openNotificationSettings')
          .timeout(_bridgeTimeout);
    } catch (_) {
      // Best effort: the permission banner remains the source of truth.
    }
  }

  /// Checks that a downloaded APK has the expected exact size, SHA-256,
  /// package, versionCode and signing certificate before the system installer
  /// is allowed to open it.
  static Future<bool> verifyUpdateApk({
    required String path,
    required String expectedPackage,
    required int expectedVersionCode,
    required String expectedSignerSha256,
    required int expectedSizeBytes,
    required String expectedSha256,
  }) async {
    if (!_isAndroid) return false;
    try {
      final verified = await _channel
          .invokeMethod<bool>('verifyUpdateApk', <String, Object>{
            'path': path,
            'packageName': expectedPackage,
            'versionCode': expectedVersionCode,
            'signerSha256': expectedSignerSha256,
            'sizeBytes': expectedSizeBytes,
            'sha256': expectedSha256,
          })
          .timeout(_verifyTimeout);
      return verified ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens a local file the app already verified (an update download).
  ///
  /// Android needs a FileProvider content URI from the native side; desktop
  /// hands the file to the OS default handler. iOS has no handler for update
  /// files, so callers fall back to the release link.
  static Future<bool> openDownloadedFile(String path) async {
    if (_isAndroid) {
      try {
        await _channel
            .invokeMethod<void>('openDownloadedFile', path)
            .timeout(_bridgeTimeout);
        return true;
      } catch (_) {
        return false;
      }
    }
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      try {
        return await launchUrl(
          Uri.file(path),
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {
        return false;
      }
    }
    return false;
  }
}
