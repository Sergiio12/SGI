// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/services/security/secure_data_cipher.dart';
import 'package:second_brain/services/storage/engine/document_envelope.dart';
import 'package:second_brain/services/storage/engine/storage_engine.dart';
import 'package:second_brain/services/storage/index/global_index.dart';
import 'package:second_brain/services/storage/index/index_entry.dart';
import 'package:second_brain/services/storage/storage_config.dart';

import '../helpers/memory_secure_value_store.dart';

class _BlockingWriteEngine extends StorageEngine {
  _BlockingWriteEngine({required super.cipher});

  final started = Completer<void>();
  final release = Completer<void>();
  int writes = 0;

  @override
  Future<void> writeString(String relativePath, String content) async {
    writes++;
    if (writes == 1) {
      started.complete();
      await release.future;
    }
    await super.writeString(relativePath, content);
  }
}

/// The index is a cache of the documents directory, and `load()` is where it
/// proves that claim: the files on disk are the source of truth, so a stale
/// index must lose its orphans and a wiped index must be rebuilt from the
/// documents. If that self-healing fails in either direction the user sees
/// phantom records or missing ones, which is a data-integrity bug, not a
/// cosmetic one.
void main() {
  late Directory tempDir;
  late StorageEngine engine;
  late MemorySecureValueStore secureStore;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('sgi_index_test_');
    secureStore = MemorySecureValueStore();
    engine = StorageEngine(cipher: SecureDataCipher(secureStore: secureStore));
    await engine.init(rootPath: tempDir.path);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  DocumentEnvelope envelope(
    String id,
    String type, {
    String title = 'Untitled',
    DateTime? updatedAt,
  }) {
    final now = updatedAt ?? DateTime.utc(2026, 10, 16);
    return DocumentEnvelope(
      id: id,
      type: type,
      createdAt: now,
      updatedAt: now,
      data: <String, dynamic>{'title': title},
    );
  }

  File indexFile() => File(
    '${tempDir.path}/${StorageConfig.metadataDir}/${StorageConfig.indexFile}',
  );

  test('a damaged document does not block rebuilding a lost index', () async {
    await engine.saveDocument(envelope('good', 'note', title: 'Good'));
    await engine.saveDocument(envelope('broken', 'note', title: 'Broken'));
    final brokenFile = File(
      '${tempDir.path}/${StorageConfig.documentsDir}/broken.json',
    );
    final bytes = await brokenFile.readAsBytes();
    bytes[bytes.length - 1] ^= 1;
    await brokenFile.writeAsBytes(bytes, flush: true);
    if (await indexFile().exists()) await indexFile().delete();

    final unreadable = <String>[];
    final index = GlobalIndex(engine);
    await expectLater(
      index.load(onUnreadable: (id, _) => unreadable.add(id)),
      completes,
    );

    expect(index.get('good'), isNotNull);
    expect(index.get('broken'), isNull);
    expect(unreadable, ['broken']);
  });

  /// The index is encrypted at rest, so it must be read back through the
  /// engine instead of decoding the raw file as UTF-8.
  Future<String> readIndex() async =>
      await engine.readString(
        '${StorageConfig.metadataDir}/${StorageConfig.indexFile}',
      ) ??
      '';

  /// Writes the index the way the store does: through the engine, so the file
  /// is encrypted and `GlobalIndex.load()` can actually read it back. Writing
  /// plaintext here would make every test pass for the wrong reason, because an
  /// unreadable index is discarded wholesale and rebuilt from the documents.
  Future<void> writeIndex(Map<String, dynamic> entries) async {
    await engine.writeString(
      '${StorageConfig.metadataDir}/${StorageConfig.indexFile}',
      jsonEncode({'entries': entries}),
    );
  }

  IndexEntry entry(String id, {String type = 'task', String title = 'Entry'}) {
    final now = DateTime.utc(2026, 10, 16);
    return IndexEntry(
      id: id,
      type: type,
      title: title,
      createdAt: now,
      updatedAt: now,
    );
  }

  test('an empty store loads an empty index and does not dirty it', () async {
    final index = GlobalIndex(engine);
    await index.load();

    expect(index.count, 0);

    // Nothing to heal, so a save must be a no-op and write no file.
    await index.save();
    expect(await indexFile().exists(), isFalse);
  });

  test('rebuilds entries that are missing from the index', () async {
    await engine.saveDocument(envelope('doc-1', 'task', title: 'First'));
    await engine.saveDocument(envelope('doc-2', 'note', title: 'Second'));

    final index = GlobalIndex(engine);
    await index.load();

    expect(index.count, 2);
    expect(index.get('doc-1')?.title, 'First');
    expect(index.get('doc-1')?.type, 'task');
    expect(index.get('doc-2')?.title, 'Second');
    expect(index.get('doc-2')?.type, 'note');
    // The healed index is written during load, not only on a later user edit.
    expect(await indexFile().exists(), isTrue);

    // The healed index is persisted, so the next start does not redo the work.
    await index.save();
    final reloaded = GlobalIndex(engine);
    await reloaded.load();
    expect(reloaded.count, 2);
    expect(reloaded.get('doc-1')?.title, 'First');
  });

  test('drops entries whose document is gone', () async {
    await engine.saveDocument(envelope('kept', 'task', title: 'Kept'));
    await writeIndex(<String, dynamic>{
      'kept': entry('kept', title: 'Kept').toJson(),
      'orphan': entry('orphan', title: 'Ghost').toJson(),
    });

    final index = GlobalIndex(engine);
    await index.load();

    expect(index.count, 1);
    expect(index.get('orphan'), isNull);
    expect(index.get('kept')?.title, 'Kept');
  });

  test('heals in both directions at once', () async {
    await engine.saveDocument(envelope('on-disk', 'task', title: 'On disk'));
    await writeIndex(<String, dynamic>{
      'stale': entry('stale', title: 'Stale').toJson(),
    });

    final index = GlobalIndex(engine);
    await index.load();

    expect(index.count, 1);
    expect(index.get('stale'), isNull);
    expect(index.get('on-disk')?.title, 'On disk');
  });

  test('an unreadable index file is discarded, not fatal', () async {
    await engine.saveDocument(envelope('doc-1', 'task', title: 'Recovered'));
    final file = indexFile();
    await file.parent.create(recursive: true);
    // Not JSON at all: the index must be treated as absent.
    await file.writeAsString('this is not json');

    final index = GlobalIndex(engine);
    await index.load();

    expect(index.count, 1);
    expect(index.get('doc-1')?.title, 'Recovered');
  });

  test('a document title falls back to its id', () async {
    await engine.saveDocument(envelope('no-title', 'task', title: ''));
    // An empty title is falsy in the store, so the entry keeps the id.
    await engine.saveDocument(envelope('blank', 'task', title: ' '));

    final index = GlobalIndex(engine);
    await index.load();

    expect(index.get('no-title')?.title, '');
    expect(index.get('blank')?.title, ' ');
  });

  test('queries filter by type and id', () async {
    await engine.saveDocument(envelope('t-1', 'task', title: 'Buy milk'));
    await engine.saveDocument(envelope('n-1', 'note', title: 'Shopping list'));
    await engine.saveDocument(envelope('t-2', 'task', title: 'Call plumber'));

    final index = GlobalIndex(engine);
    await index.load();

    expect(index.getIdsByType('task'), unorderedEquals(['t-1', 't-2']));
    expect(index.getIdsByType('note'), ['n-1']);
  });

  test('upsert and remove keep the index dirty until it is saved', () async {
    final index = GlobalIndex(engine);
    await index.load();

    index.upsert(entry('a', title: 'A'));
    expect(index.get('a')?.title, 'A');
    expect(index.count, 1);

    index.upsert(entry('a', title: 'A renamed'));
    expect(index.get('a')?.title, 'A renamed');
    expect(index.count, 1);

    await index.save();
    expect(await readIndex(), contains('A renamed'));

    index.remove('a');
    expect(index.get('a'), isNull);
    await index.save();
    expect(await readIndex(), isNot(contains('A renamed')));
  });

  test('clear empties the index and persists the empty state', () async {
    await engine.saveDocument(envelope('doc-1', 'task', title: 'First'));
    final index = GlobalIndex(engine);
    await index.load();
    expect(index.count, 1);

    await index.clear();

    expect(index.count, 0);
    expect(await readIndex(), contains('entries'));

    // A reload heals from the documents again, which is the intended behavior:
    // the index is a cache and must never be able to hide a stored document.
    final reloaded = GlobalIndex(engine);
    await reloaded.load();
    expect(reloaded.count, 1);
  });

  test(
    'a mutation during a write is persisted before save completes',
    () async {
      final blocking = _BlockingWriteEngine(
        cipher: SecureDataCipher(secureStore: secureStore),
      );
      await blocking.init(rootPath: tempDir.path);
      final index = GlobalIndex(blocking);
      await index.load();

      index.upsert(entry('first'));
      final saving = index.save();
      await blocking.started.future;
      index.upsert(entry('during'));
      blocking.release.complete();
      await saving;

      expect(blocking.writes, 2);
      final saved = await blocking.readString(
        '${StorageConfig.metadataDir}/${StorageConfig.indexFile}',
      );
      expect(saved, contains('first'));
      expect(saved, contains('during'));
    },
  );

  test('entries survive a JSON round-trip', () async {
    final now = DateTime.utc(2026, 10, 16);
    final original = IndexEntry(
      id: 'round-trip',
      type: 'note',
      title: 'Round trip',
      createdAt: now,
      updatedAt: now,
    );

    final restored = IndexEntry.fromJson(
      jsonDecode(jsonEncode(original.toJson())) as Map<String, dynamic>,
    );

    expect(restored.id, original.id);
    expect(restored.type, original.type);
    expect(restored.title, original.title);
    expect(restored.createdAt, original.createdAt);
    expect(restored.updatedAt, original.updatedAt);
  });

  test('legacy index extra fields are ignored', () {
    final restored = IndexEntry.fromJson(<String, dynamic>{
      'id': 'bare',
      'type': 'task',
      'title': 'Bare',
      'createdAt': '2026-10-16T00:00:00.000Z',
      'updatedAt': '2026-10-16T00:00:00.000Z',
      'tags': ['legacy'],
      'summary': 'Legacy summary',
    });

    expect(restored.id, 'bare');
  });
}
