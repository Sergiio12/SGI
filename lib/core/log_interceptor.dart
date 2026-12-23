// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../utils/logging.dart';

/// Logs app lifecycle events in one place so every transition has the same
/// shape in the diagnostics log.
class LogInterceptor {
  static void lifecycle(String event, {Map<String, dynamic>? data}) {
    final msg = data != null ? '$event $data' : event;
    AppLogger().info(msg, category: LogCategory.lifecycle);
  }
}
