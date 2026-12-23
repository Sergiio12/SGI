// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/utils/debouncer.dart';

void main() {
  test('flush waits for an in-flight asynchronous action', () async {
    final debouncer = Debouncer(delay: const Duration(seconds: 1));
    final gate = Completer<void>();
    var completed = false;

    debouncer.call(() async {
      await gate.future;
      completed = true;
    });
    final flush = debouncer.flush();
    await Future<void>.delayed(Duration.zero);

    expect(completed, isFalse);
    gate.complete();
    await flush;
    expect(completed, isTrue);
    debouncer.dispose();
  });

  test('a failed action stays queued for the next flush', () async {
    final debouncer = Debouncer(delay: const Duration(seconds: 1));
    var attempts = 0;

    debouncer.call(() async {
      attempts++;
      if (attempts == 1) throw StateError('disk full');
    });

    await expectLater(debouncer.flush(), throwsStateError);
    await debouncer.flush();

    expect(attempts, 2);
    debouncer.dispose();
  });

  test('replaces pending work with the most recent action', () async {
    final debouncer = Debouncer(delay: const Duration(milliseconds: 10));
    final calls = <int>[];

    debouncer.call(() => calls.add(1));
    debouncer.call(() => calls.add(2));
    await Future<void>.delayed(const Duration(milliseconds: 30));

    expect(calls, [2]);
    debouncer.dispose();
  });
}
