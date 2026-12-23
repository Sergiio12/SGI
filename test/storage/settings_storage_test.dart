// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/services/storage/settings_storage.dart';

import '../helpers/in_memory_storage_engine.dart';

class _DelayedFirstWriteEngine extends InMemoryStorageEngine {
  final releaseFirstWrite = Completer<void>();
  int writes = 0;

  @override
  Future<void> writeString(String relativePath, String content) async {
    writes++;
    if (writes == 1) await releaseFirstWrite.future;
    await super.writeString(relativePath, content);
  }
}

void main() {
  test('a newer whole-file write cannot land before an older one', () async {
    final engine = _DelayedFirstWriteEngine();
    final storage = SettingsStorage(engine);

    final first = storage.setString('first', 'one');
    await Future<void>.delayed(Duration.zero);
    final second = storage.setString('second', 'two');

    engine.releaseFirstWrite.complete();
    await Future.wait([first, second]);

    final saved =
        jsonDecode((await engine.readString('metadata/settings.json'))!)
            as Map<String, dynamic>;
    expect(saved['first'], 'one');
    expect(saved['second'], 'two');
  });
}
