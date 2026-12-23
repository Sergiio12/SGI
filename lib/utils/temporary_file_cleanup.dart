// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart' as path_provider;

import 'logging.dart';

const _previewDirectoryName = 'sgi_decrypted_previews';
const List<String> _stagingDirectoryPrefixes = [
  'sgi_backup_staging_',
  'sgi_export_staging_',
];
const _staleTemporaryArtifactAge = Duration(days: 1);
const _managedTemporaryExtensions = {'pdf', 'md', 'json', 'xlsx', 'zip'};

/// Schedules deletion of a temporary file created for an OS share or external
/// viewer. The grace period lets the receiving app finish reading its
/// temporary content URI while keeping the file out of persistent app storage.
void scheduleTemporaryFileDeletion(
  File file, {
  Duration delay = const Duration(minutes: 10),
}) {
  unawaited(_deleteAfterDelay(file, delay));
}

/// Schedules deletion of a temporary plaintext export after a share grace
/// period. Kept as a descriptive alias for call sites that export user data.
void scheduleTemporaryPlaintextDeletion(
  File file, {
  Duration delay = const Duration(minutes: 10),
}) => scheduleTemporaryFileDeletion(file, delay: delay);

/// Removes abandoned SGI-created exports and decrypted previews from an earlier
/// app session. Only app-prefixed files older than a day are eligible; recent
/// files are left alone in case a share target is still reading them. This is
/// best-effort cleanup, not secure erasure.
Future<int> cleanupAbandonedTemporaryExports({
  Future<Directory> Function()? temporaryDirectoryProvider,
  DateTime? now,
  Duration minimumAge = _staleTemporaryArtifactAge,
}) async {
  Object? firstError;
  StackTrace? firstStack;
  var removedCount = 0;
  final cutoff = (now ?? DateTime.now()).subtract(minimumAge);

  Future<bool> removeIfStale(File file, {bool anyAge = false}) async {
    try {
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
          FileSystemEntityType.file) {
        return false;
      }
      if (!anyAge && !(await file.lastModified()).isBefore(cutoff)) {
        return false;
      }
      await file.delete();
      return true;
    } catch (error, stack) {
      firstError ??= error;
      firstStack ??= stack;
      return false;
    }
  }

  Future<bool> removeStaleStagingDirectory(Directory directory) async {
    try {
      if (await FileSystemEntity.type(directory.path, followLinks: false) !=
          FileSystemEntityType.directory) {
        return false;
      }
      if (!(await directory.stat()).modified.isBefore(cutoff)) return false;
      await directory.delete(recursive: true);
      return true;
    } catch (error, stack) {
      firstError ??= error;
      firstStack ??= stack;
      return false;
    }
  }

  try {
    final tempDirectory =
        await (temporaryDirectoryProvider ??
            path_provider.getTemporaryDirectory)();
    if (!await tempDirectory.exists()) return 0;

    await for (final entity in tempDirectory.list(followLinks: false)) {
      if (entity is File && _isManagedExport(p.basename(entity.path))) {
        if (await removeIfStale(entity)) removedCount++;
        continue;
      }
      if (entity is! Directory) continue;
      final name = p.basename(entity.path);
      if (_stagingDirectoryPrefixes.any(name.startsWith)) {
        if (await removeStaleStagingDirectory(entity)) removedCount++;
        continue;
      }
      if (name != _previewDirectoryName ||
          await FileSystemEntity.type(entity.path, followLinks: false) !=
              FileSystemEntityType.directory) {
        continue;
      }

      // Preview files are stored directly in this directory. They are
      // decrypted private data, so remove them on every start regardless of
      // age; only our own namespace is touched.
      await for (final preview in entity.list(followLinks: false)) {
        if (preview is File && await removeIfStale(preview, anyAge: true)) {
          removedCount++;
        }
      }
    }
  } catch (error, stack) {
    firstError ??= error;
    firstStack ??= stack;
  }

  if (removedCount > 0) {
    AppLogger().info(
      'Removed $removedCount abandoned temporary export or preview file(s)',
      category: LogCategory.export_,
    );
  }
  if (firstError != null) {
    AppLogger().warning(
      'Could not completely clean abandoned temporary exports',
      category: LogCategory.export_,
      error: firstError,
      stack: firstStack,
    );
  }
  return removedCount;
}

bool _isManagedExport(String name) {
  final lowerName = name.toLowerCase();
  if (!lowerName.startsWith('sgi_export_') &&
      !lowerName.startsWith('sgi_backup_') &&
      !lowerName.startsWith('sgi_internal_backup_') &&
      !lowerName.startsWith('sgi_restore_archive_')) {
    return false;
  }
  final extension = lowerName.contains('.')
      ? lowerName.substring(lowerName.lastIndexOf('.') + 1)
      : '';
  return _managedTemporaryExtensions.contains(extension);
}

Future<void> _deleteAfterDelay(File file, Duration delay) async {
  await Future<void>.delayed(delay);
  try {
    if (await file.exists()) await file.delete();
  } catch (error, stack) {
    AppLogger().warning(
      'Could not remove a temporary SGI file',
      category: LogCategory.export_,
      error: error,
      stack: stack,
    );
  }
}
