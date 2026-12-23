// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/services/app_control_service.dart';
import 'package:second_brain/widgets/quick_capture_fab.dart';

void main() {
  tearDown(() {
    AppControlService.current.value = RemoteAppControl.allowAll;
  });

  test('quick capture follows the signed disabled-modules list', () {
    expect(isQuickCaptureEnabled('task'), isTrue);
    expect(isQuickCaptureEnabled('note'), isTrue);
    expect(isQuickCaptureEnabled('unknown'), isTrue);

    AppControlService.current.value = const RemoteAppControl(
      disabledModules: {'tasks', 'notes'},
    );

    expect(isQuickCaptureEnabled('task'), isFalse);
    expect(isQuickCaptureEnabled('note'), isFalse);
    expect(isQuickCaptureEnabled('project'), isTrue);
  });
}
