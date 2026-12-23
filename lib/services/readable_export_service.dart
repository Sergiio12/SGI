// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'storage/engine/storage_engine.dart';
import 'storage/storage_config.dart';

class ReadableExportResult {
  const ReadableExportResult({
    required this.file,
    required this.documents,
    required this.dailyPlans,
    required this.skippedUnreadable,
  });

  final File file;
  final int documents;
  final int dailyPlans;
  final int skippedUnreadable;
}

/// Builds an explicitly user-requested, unencrypted JSON archive with the
/// active records and daily plans. Settings, API keys, attachments, trash and
/// backups are deliberately excluded.
class ReadableExportService {
  ReadableExportService._();

  static const String format = 'sgi-readable-export';
  static const int formatVersion = 1;
  static const int maxArchiveBytes = 128 * 1024 * 1024;

  static final RegExp _safeDocumentId = RegExp(r'^[A-Za-z0-9._-]+$');
  static final RegExp _dailyPlanName = RegExp(r'^\d{4}-\d{2}-\d{2}\.json$');

  static Future<ReadableExportResult> createArchive(
    StorageEngine engine, {
    Directory? outputDirectory,
    DateTime? now,
  }) async {
    final outDir = outputDirectory ?? await getTemporaryDirectory();
    final stamp = (now ?? DateTime.now()).toUtc().microsecondsSinceEpoch;
    // These prefixes are managed by cleanupAbandonedTemporaryExports, so a
    // crash mid-export does not leave plaintext JSON behind indefinitely.
    final staging = await Directory(
      p.join(outDir.path, 'sgi_export_staging_readable_$stamp'),
    ).create(recursive: true);
    final zipPath = p.join(outDir.path, 'sgi_export_readable_$stamp.zip');
    final zipFile = File(zipPath);

    try {
      final documentsDir = await Directory(
        p.join(staging.path, 'documents'),
      ).create(recursive: true);
      final plansDir = await Directory(
        p.join(staging.path, 'daily_plans'),
      ).create(recursive: true);

      var documents = 0;
      var dailyPlans = 0;
      var skipped = 0;

      final ids = (await engine.listDocumentIds()).toList()..sort();
      for (final id in ids) {
        if (id == '.' ||
            id == '..' ||
            !_safeDocumentId.hasMatch(id) ||
            p.basename(id) != id) {
          skipped++;
          continue;
        }
        try {
          final raw = await engine.readString(
            '${StorageConfig.documentsDir}/$id.json',
          );
          if (raw == null) {
            skipped++;
            continue;
          }
          await File(
            p.join(documentsDir.path, '$id.json'),
          ).writeAsString(_prettyJson(raw), flush: true);
          documents++;
        } catch (_) {
          skipped++;
        }
      }

      final plansSource = Directory(
        p.join(
          await engine.getRootPath(),
          StorageConfig.metadataDir,
          'daily_plans',
        ),
      );
      if (await plansSource.exists()) {
        final entities = await plansSource.list(followLinks: false).toList();
        entities.sort((a, b) => a.path.compareTo(b.path));
        for (final entity in entities) {
          if (entity is! File) continue;
          final name = p.basename(entity.path);
          if (!_dailyPlanName.hasMatch(name)) continue;
          try {
            final raw = await engine.readString(
              '${StorageConfig.metadataDir}/daily_plans/$name',
            );
            if (raw == null) {
              skipped++;
              continue;
            }
            await File(
              p.join(plansDir.path, name),
            ).writeAsString(_prettyJson(raw), flush: true);
            dailyPlans++;
          } catch (_) {
            skipped++;
          }
        }
      }

      if (documents == 0 && await documentsDir.exists()) {
        await documentsDir.delete(recursive: true);
      }
      if (dailyPlans == 0 && await plansDir.exists()) {
        await plansDir.delete(recursive: true);
      }

      final manifest = <String, Object>{
        'format': format,
        'version': formatVersion,
        'exportedAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
        'documents': documents,
        'dailyPlans': dailyPlans,
        'skippedUnreadable': skipped,
        'includes': ['documents/*.json', 'daily_plans/*.json'],
        'excludes': [
          'attachments',
          'settings',
          'trash',
          'backups',
          'api keys',
        ],
        'warning':
            'Plaintext JSON export. Anyone with this ZIP file can read its contents.',
      };
      await File(p.join(staging.path, 'manifest.json')).writeAsString(
        '${const JsonEncoder.withIndent('  ').convert(manifest)}\n',
        flush: true,
      );

      await _zipDirectory(staging, zipPath);
      final length = await zipFile.length();
      if (length > maxArchiveBytes) {
        throw const FormatException(
          'The readable export exceeds the 128 MiB archive limit.',
        );
      }
      return ReadableExportResult(
        file: zipFile,
        documents: documents,
        dailyPlans: dailyPlans,
        skippedUnreadable: skipped,
      );
    } catch (_) {
      if (await zipFile.exists()) await zipFile.delete();
      rethrow;
    } finally {
      try {
        if (await staging.exists()) await staging.delete(recursive: true);
      } catch (_) {
        // Best-effort cleanup of plaintext staging files.
      }
    }
  }

  static String _prettyJson(String raw) {
    try {
      return '${const JsonEncoder.withIndent('  ').convert(jsonDecode(raw))}\n';
    } on Object {
      return raw.endsWith('\n') ? raw : '$raw\n';
    }
  }

  static Future<void> _zipDirectory(Directory source, String zipPath) async {
    final sourcePath = source.path;
    await Isolate.run(() async {
      final encoder = ZipFileEncoder();
      try {
        await encoder.zipDirectoryAsync(
          Directory(sourcePath),
          filename: zipPath,
          followLinks: false,
        );
      } catch (_) {
        try {
          encoder.closeSync();
        } catch (_) {
          // The output stream may already be closed.
        }
        rethrow;
      }
    });
  }
}