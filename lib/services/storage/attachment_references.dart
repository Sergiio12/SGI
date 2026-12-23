// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../interfaces/storage_service_interface.dart';

/// Collects every secure attachment path still referenced by [livePaths] or
/// by notes and diary entries kept in the trash.
Future<Set<String>> collectReferencedAttachmentPaths(
  IStorageService storage, {
  required Set<String> livePaths,
}) async {
  final referenced = <String>{...livePaths};
  for (final note in await storage.loadTrashNotes()) {
    referenced.addAll(note.attachments.map((attachment) => attachment.path));
  }
  for (final entry in await storage.loadTrashDiaryEntries()) {
    referenced.addAll(entry.imagePaths);
  }
  return referenced;
}
