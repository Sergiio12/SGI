// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/services/app_permissions.dart';

void main() {
  test('pending lists every denied permission and allGranted ignores none', () {
    const status = AppPermissionStatus(
      notifications: false,
      exactAlarms: true,
      location: false,
    );

    expect(status.pending, [
      AppPermission.notifications,
      AppPermission.location,
    ]);
    expect(status.allGranted, isFalse);
    expect(status.granted(AppPermission.exactAlarms), isTrue);
  });

  test('the granted snapshot has no pending permissions', () {
    expect(AppPermissionStatus.ready.pending, isEmpty);
    expect(AppPermissionStatus.ready.allGranted, isTrue);
  });

  test('concurrent refreshes share one in-flight check', () async {
    final first = AppPermissions.refresh();
    final second = AppPermissions.refresh();
    expect(identical(first, second), isTrue);
    expect((await first).allGranted, isTrue);
  });
}
