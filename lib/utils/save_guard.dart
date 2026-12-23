// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'localization.dart';
import 'logging.dart';
import 'notification_service_v2.dart';

/// Refuses to persist a collection that was never read successfully.
///
/// Every provider here saves its collection as a whole: the storage layer
/// writes the documents it is given and deletes the ones that are not in the
/// list. After a failed read the in-memory list only holds what this session
/// created, so saving it would drop every stored document of that type. Until
/// the data has been read, the honest thing to do is keep the change in memory
/// and say why.
///
/// Usage: `if (!await maySave(who: 'BooksProvider', isLoaded: _isLoaded)) return;`
Future<bool> maySave({required String who, required bool isLoaded}) async =>
    ensureLoaded(who: who, isLoaded: isLoaded);

/// Returns false and tells the user when a collection was never read.
///
/// Add/update methods call this before mutating memory: accepting a record
/// that the deferred save will refuse would report a success that never
/// reaches disk.
bool ensureLoaded({required String who, required bool isLoaded}) {
  if (isLoaded) return true;
  AppLogger().warning(
    '$who: write blocked, the stored data was never read',
    category: LogCategory.provider,
  );
  showErrorDialog(currentLocalizations().saveBlockedUnreadable);
  return false;
}
