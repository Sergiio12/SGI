// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:second_brain/services/readable_export_service.dart';
import 'package:second_brain/services/security/secure_data_cipher.dart';
import 'package:second_brain/services/storage/engine/storage_engine.dart';
import 'package:second_brain/services/storage/storage_config.dart';

import '../helpers/memory_secure_value_store.dart';

void main() {
  late Directory tempDir;
  late StorageEngine engine;
  late Directory outDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('sgi_readable_export_');
    engine = StorageEngine(
      cipher: SecureDataCipher(secureStore: MemorySecureValueStore()),
    );
    await engine.init(rootPath: '${tempDir.path}/local_store');
    outDir = await Directory('${tempDir.path}/out').create();
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  Future<void> writePlain(
    String relativePath,
    Object? content, {
    bool pretty = false,
  }) async {
    final text = content is String
        ? content
        : pretty
        ? const JsonEncoder.withIndent('  ').convert(content)
        : jsonEncode(content);
    await engine.writeString(relativePath, text);
  }

  Archive decodeArchive(ReadableExportResult result) =>
      ZipDecoder().decodeBytes(result.file.readAsBytesSync());

  String entryText(Archive archive, String name) {
    final file = archive.files.singleWhere((entry) => entry.name == name);
    return utf8.decode(file.content as List<int>);
  }

  test('exports readable documents and daily plans without secrets', () async {
    await writePlain('${StorageConfig.documentsDir}/a.json', {
      'id': 'a',
      'title': 'Tarea uno',
      'nested': {'value': 1},
    });
    await writePlain('${StorageConfig.documentsDir}/b.json', {
      'id': 'b',
      'title': 'Nota dos',
    });
    await writePlain(
      '${StorageConfig.metadataDir}/daily_plans/2026-12-20.json',
      {'intention': 'Revisar agenda', 'blocks': []},
    );
    await writePlain(
      '${StorageConfig.metadataDir}/daily_plans/ignore.txt',
      'not a plan',
    );
    await writePlain(
      '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}',
      {'google_search_api_key': 'secret-value'},
    );
    await writePlain('${StorageConfig.attachmentsDir}/att.json', 'secret');
    await writePlain('${StorageConfig.trashDir}/c.json', {'id': 'c'});
    // A damaged ciphertext must not abort the export; it is counted as skipped.
    final root = await engine.getRootPath();
    await File(
      p.join(root, StorageConfig.documentsDir, 'broken.json'),
    ).writeAsString('not encrypted');

    final result = await ReadableExportService.createArchive(
      engine,
      outputDirectory: outDir,
      now: DateTime.utc(2026, 12, 21, 12),
    );

    expect(result.file.existsSync(), isTrue);
    expect(p.basename(result.file.path), startsWith('sgi_export_readable_'));
    expect(result.file.path, endsWith('.zip'));
    expect(result.documents, 2);
    expect(result.dailyPlans, 1);
    expect(result.skippedUnreadable, 1);

    final archive = decodeArchive(result);
    final names = archive.files.map((entry) => entry.name).toSet();
    expect(names, contains('manifest.json'));
    expect(names, contains('documents/a.json'));
    expect(names, contains('documents/b.json'));
    expect(names, contains('daily_plans/2026-12-20.json'));
    expect(names, isNot(contains('documents/broken.json')));
    expect(names, isNot(contains('daily_plans/ignore.txt')));
    expect(names.any((name) => name.contains('settings')), isFalse);
    expect(names.any((name) => name.contains('attachments')), isFalse);
    expect(names.any((name) => name.contains('trash')), isFalse);

    final manifest = jsonDecode(entryText(archive, 'manifest.json')) as Map;
    expect(manifest['format'], ReadableExportService.format);
    expect(manifest['version'], ReadableExportService.formatVersion);
    expect(manifest['documents'], 2);
    expect(manifest['dailyPlans'], 1);
    expect(manifest['skippedUnreadable'], 1);
    expect(manifest['exportedAt'], '2026-12-21T12:00:00.000Z');
    expect(manifest['includes'], contains('documents/*.json'));
    expect(
      (manifest['excludes'] as List).cast<String>(),
      containsAll(<String>[
        'attachments',
        'settings',
        'trash',
        'backups',
        'api keys',
      ]),
    );

    final document = entryText(archive, 'documents/a.json');
    expect(document, contains('"title": "Tarea uno"'));
    expect(document.trim().split('\n').length, greaterThan(1));
    expect(entryText(archive, 'daily_plans/2026-12-20.json'), contains('Revisar agenda'));

    // The staging directory must not leak plaintext after the ZIP is created.
    final leftovers = outDir.listSync().map((entry) => entry.path).toList();
    expect(leftovers.length, 1);
    expect(leftovers.single, result.file.path);
  });

  test('creates an empty export with only its manifest', () async {
    final result = await ReadableExportService.createArchive(
      engine,
      outputDirectory: outDir,
      now: DateTime.utc(2026, 12, 21, 12),
    );
    expect(result.documents, 0);
    expect(result.dailyPlans, 0);
    expect(result.skippedUnreadable, 0);
    final archive = decodeArchive(result);
    expect(archive.files.map((entry) => entry.name).toSet(), {
      'manifest.json',
    });
  });
}