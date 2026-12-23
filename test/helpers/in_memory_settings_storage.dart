// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:second_brain/services/storage/settings_storage.dart';

import 'in_memory_storage_engine.dart';

/// [SettingsStorage] over [InMemoryStorageEngine].
///
/// A widget test that builds `SettingsProvider` and then toggles a preference
/// schedules a batched write 1.5 s later. With the real engine that write needs
/// a root directory from `path_provider`, which does not exist under
/// `flutter test`, so the write failed in the background and left an error in
/// the log (or a `MissingPluginException`, depending on the platform). This
/// keeps the cache and the JSON round-trip identical without touching disk.
class InMemorySettingsStorage extends SettingsStorage {
  InMemorySettingsStorage([InMemoryStorageEngine? engine])
      : super(engine ?? InMemoryStorageEngine());
}
