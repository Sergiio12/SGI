// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

/// Returns true only when [file] is a regular file whose resolved path is a
/// descendant of [directory]. Symlink checks and canonical containment are
/// required before treating imported metadata as authority to delete a file.
Future<bool> isSafeRegularFileWithinDirectory(
  File file,
  Directory directory,
) async {
  try {
    if (await FileSystemEntity.type(directory.path, followLinks: false) !=
            FileSystemEntityType.directory ||
        await FileSystemEntity.type(file.path, followLinks: false) !=
            FileSystemEntityType.file) {
      return false;
    }

    final rootPath = await directory.resolveSymbolicLinks();
    final filePath = await file.resolveSymbolicLinks();
    final separator = Platform.pathSeparator;
    final normalizedRoot = Platform.isWindows ? rootPath.toLowerCase() : rootPath;
    final normalizedFile = Platform.isWindows ? filePath.toLowerCase() : filePath;
    final rootPrefix = normalizedRoot.endsWith(separator)
        ? normalizedRoot
        : '$normalizedRoot$separator';
    return normalizedFile.startsWith(rootPrefix);
  } on Object {
    // If canonical containment cannot be established, the safe answer is no.
    return false;
  }
}
