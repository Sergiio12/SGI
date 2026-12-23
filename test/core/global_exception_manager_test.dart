// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:second_brain/core/global_exception_manager.dart';

class _PrivateProbeException implements Exception {
  const _PrivateProbeException(this.privateText);

  final String privateText;

  @override
  String toString() => privateText;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('GlobalExceptionManager', () {
    test('stores safe metadata but never retains exception text', () {
      final manager = GlobalExceptionManager(includeDebugStackTrace: false);
      const privateText = 'PRIVATE_SENTINEL_should_never_be_displayed';

      final report = manager.record(
        const _PrivateProbeException(privateText),
        StackTrace.current,
        source: GlobalErrorSource.zone,
      );

      expect(report.errorType, '_PrivateProbeException');
      expect(report.source, GlobalErrorSource.zone);
      expect(report.id, startsWith('E-'));
      expect(report.stackTrace, isEmpty);
      expect(manager.reports, hasLength(1));
      expect(report.errorType, isNot(contains(privateText)));
      expect(report.stackTrace, isNot(contains(privateText)));
      manager.dispose();
    });

    test('deduplicates the same error type and stack in its short window', () {
      final manager = GlobalExceptionManager(includeDebugStackTrace: false);
      final stack = StackTrace.fromString('trace\n#0 stableFrame');

      final first = manager.record(
        StateError('private one'),
        stack,
        source: GlobalErrorSource.flutterFramework,
      );
      final duplicate = manager.record(
        StateError('private two'),
        stack,
        source: GlobalErrorSource.zone,
      );

      expect(duplicate.id, first.id);
      expect(manager.reports, hasLength(1));
      manager.dispose();
    });

    test('a layout overflow is recorded but never opens the modal', () {
      final manager = GlobalExceptionManager(includeDebugStackTrace: false);
      final stack = StackTrace.fromString('trace\n#0 RenderFlex.performLayout');

      final report = manager.record(
        FlutterError(
          'A RenderFlex overflowed by 12 pixels on the right.',
        ),
        stack,
        source: GlobalErrorSource.flutterFramework,
      );

      expect(report.isTransient, isTrue);
      expect(manager.reports, hasLength(1));
      // The dialog is what made a clipped row feel like a broken app: the
      // framework already paints the overflow, so repeating it every rebuild
      // as a modal is noise, not information.
      expect(manager.currentDialog, isNull);

      manager.dispose();
    });

    test('dismissing a banner keeps diagnostics; clear removes both', () {
      final manager = GlobalExceptionManager(includeDebugStackTrace: false);
      manager.record(
        StateError('private text'),
        StackTrace.current,
        source: GlobalErrorSource.platformDispatcher,
      );

      expect(manager.currentBanner, isNotNull);
      manager.dismissBanner();
      expect(manager.currentBanner, isNull);
      expect(manager.reports, hasLength(1));

      manager.clearHistory();
      expect(manager.currentBanner, isNull);
      expect(manager.reports, isEmpty);
      manager.dispose();
    });

    test('repeats of an error the user closed do not reopen the modal', () {
      final manager = GlobalExceptionManager(includeDebugStackTrace: false);
      final stack = StackTrace.fromString('trace\n#0 stableFrame');

      manager.record(
        StateError('first'),
        stack,
        source: GlobalErrorSource.flutterFramework,
      );
      expect(manager.currentDialog, isNotNull);

      manager.dismissDialog();
      expect(manager.currentDialog, isNull);

      manager.record(
        StateError('repeat'),
        stack,
        source: GlobalErrorSource.flutterFramework,
      );
      expect(manager.currentDialog, isNull);
      expect(manager.reports, hasLength(1));
      manager.dispose();
    });

    test('dropDialog clears a pending modal without silencing its repeats',
        () {
      final manager = GlobalExceptionManager(includeDebugStackTrace: false);
      final stack = StackTrace.fromString('trace\n#0 stableFrame');

      manager.record(
        StateError('pending'),
        stack,
        source: GlobalErrorSource.flutterFramework,
      );
      expect(manager.currentDialog, isNotNull);

      manager.dropDialog();
      expect(manager.currentDialog, isNull);

      manager.record(
        StateError('pending again'),
        stack,
        source: GlobalErrorSource.flutterFramework,
      );
      expect(manager.currentDialog, isNotNull);
      manager.dispose();
    });

    test('a new failure still opens its modal right after one was closed', () {
      // The old close-cooldown silently dropped a genuinely different error
      // reported just after the user dismissed a modal; the queue must keep it.
      final manager = GlobalExceptionManager(includeDebugStackTrace: false);

      manager.record(
        StateError('first failure'),
        StackTrace.fromString('trace\n#0 firstFrame'),
        source: GlobalErrorSource.zone,
      );
      manager.dismissDialog();

      manager.record(
        ArgumentError('second failure'),
        StackTrace.fromString('trace\n#0 secondFrame'),
        source: GlobalErrorSource.zone,
      );
      expect(manager.currentDialog, isNotNull);
      manager.dispose();
    });

    test('takeDialog shows one modal at a time and queues the next failure',
        () {
      final manager = GlobalExceptionManager(includeDebugStackTrace: false);
      final firstStack = StackTrace.fromString('trace\n#0 firstFrame');
      final secondStack = StackTrace.fromString('trace\n#0 secondFrame');

      final first = manager.record(
        StateError('first'),
        firstStack,
        source: GlobalErrorSource.zone,
      );
      final second = manager.record(
        ArgumentError('second'),
        secondStack,
        source: GlobalErrorSource.zone,
      );

      final shown = manager.takeDialog();
      expect(shown, isNotNull);
      expect(shown!.fingerprint, first.fingerprint);

      // While the first modal is on screen there is nothing new to take, and
      // the queued report only surfaces once the user closes the modal.
      expect(manager.takeDialog(), isNull);
      manager.closeDialog(shown);

      final next = manager.takeDialog();
      expect(next, isNotNull);
      expect(next!.fingerprint, second.fingerprint);
      manager.dispose();
    });

    test('closing the modal silences repeats keyed on the failure itself', () {
      // The suppression must survive the dedupe window forgetting the first
      // record: the same failure re-reported later still must not reopen.
      final manager = GlobalExceptionManager(includeDebugStackTrace: false);
      final stack = StackTrace.fromString('trace\n#0 stableFrame');

      final first = manager.record(
        StateError('first'),
        stack,
        source: GlobalErrorSource.zone,
      );
      manager.closeDialog(first);

      final repeat = manager.record(
        StateError('repeat'),
        stack,
        source: GlobalErrorSource.flutterFramework,
      );
      expect(repeat.fingerprint, first.fingerprint);
      expect(manager.currentDialog, isNull);
      manager.dispose();
    });
  });
}
