// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/services/security/secure_screen_service.dart';

void main() {
  setUp(SecureScreenService.resetForTest);
  tearDown(SecureScreenService.resetForTest);

  test(
    'allows captures temporarily and restores the privacy preference',
    () async {
      final calls = <bool>[];
      SecureScreenService.debugSetSecureFlag = (enabled) async {
        calls.add(enabled);
        return true;
      };

      await SecureScreenService.apply(true);
      await SecureScreenService.allowCapture();
      await SecureScreenService.allowCapture();
      await SecureScreenService.apply(true, force: true);
      await SecureScreenService.restoreCapture(true);
      await SecureScreenService.restoreCapture(true);

      expect(calls, [true, false, false, true]);
    },
  );

  test(
    'restores the flag when the capture page closes before apply ends',
    () async {
      final calls = <bool>[];
      final firstCapture = Completer<bool>();
      SecureScreenService.debugSetSecureFlag = (enabled) {
        calls.add(enabled);
        if (!enabled && !firstCapture.isCompleted) return firstCapture.future;
        return Future.value(true);
      };

      await SecureScreenService.apply(true);
      final allow = SecureScreenService.allowCapture();
      await Future<void>.delayed(Duration.zero);
      final restore = SecureScreenService.restoreCapture(true);
      firstCapture.complete(true);
      await Future.wait([allow, restore]);

      expect(calls, [true, false, true]);
    },
  );
}
