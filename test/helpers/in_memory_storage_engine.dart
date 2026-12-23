// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:second_brain/services/storage/engine/storage_engine.dart';

/// [StorageEngine] whose documents live in a map instead of on disk.
///
/// The real engine resolves its root through `StorageEngine.init`, which asks
/// `path_provider` for the documents directory: a channel that does not exist
/// under `flutter test`. Overriding the two string entry points keeps the
/// composite behaviour (write then read returns the same bytes) without any
/// I/O, so a test can still assert that settings survive a reload.
///
/// Path validation, encryption and recovery are deliberately not exercised
/// here: they have their own tests against a real temporary directory.
class InMemoryStorageEngine extends StorageEngine {
  final Map<String, String> _documents = {};

  @override
  Future<void> writeString(String relativePath, String content) async {
    _documents[relativePath] = content;
  }

  @override
  Future<String?> readString(String relativePath) async {
    return _documents[relativePath];
  }
}
