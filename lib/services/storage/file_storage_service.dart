// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import 'dart:io';

import 'package:cryptography/dart.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/book.dart';
import '../../models/diary_entry.dart';
import '../../models/event.dart';
import '../../models/event_type_config.dart';
import '../../models/finance_asset.dart';
import '../../models/finance_category_model.dart';
import '../../models/finance_transaction.dart';
import '../../models/monthly_budget.dart';
import '../../models/patrimony_snapshot.dart';
import '../../models/goal.dart';
import '../../models/note.dart';
import '../../models/notebook_info.dart';
import '../../models/project.dart';
import '../../models/tag.dart';
import '../../models/task.dart';
import '../../models/gym_entry.dart';
import '../../models/media_item.dart';
import '../../models/game_item.dart';
import '../../models/medication.dart';
import '../../models/parking_record.dart';
import '../../models/recurring_transaction.dart';
import '../../models/trip.dart';
import '../interfaces/storage_service_interface.dart';
import '../../utils/file_path_safety.dart';
import '../../utils/logging.dart';
import 'engine/document_envelope.dart';
import 'engine/storage_engine.dart';
import 'index/global_index.dart';
import 'index/index_entry.dart';
import 'backup/backup_manager.dart';
import 'storage_config.dart';
import 'storage_recovery_exception.dart';

class FileStorageService implements IStorageService {
  static const String _projectBundleJournalPath =
      '${StorageConfig.tempDir}/project_bundle_transaction.json';
  static const String _legacyAttachmentMigrationPath =
      '${StorageConfig.metadataDir}/legacy_attachments_migrated_v1';
  static const String _dailyPlanPrunedAtPath =
      '${StorageConfig.metadataDir}/daily_plans_pruned_at';
  static const int _dailyPlanRetentionDays = 730;
  static final RegExp _safeBundleId = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

  late final StorageEngine _engine;
  StorageEngine get engine => _engine;
  late final GlobalIndex _index;
  GlobalIndex get index => _index;
  late final BackupManager _backupManager;
  BackupManager get backupManager => _backupManager;

  @override
  Future<void> Function()? onTrashChanged;

  /// Ids of the documents this session could not deserialize. They are skipped
  /// when loading, and kept on disk instead of being deleted by the next save.
  final Set<String> _unreadableDocumentIds = {};

  /// Objects already written during this session, keyed by document id.
  /// Providers pass the same instance for unchanged items, so a bulk save can
  /// skip JSON encoding and hashing the whole collection for one edit.
  final Map<String, Object?> _persistedItems = {};

  /// Trash documents already seen this session, so moving one item does not
  /// require decrypting the whole trash. Invalidated on restore, empty/clear
  /// and permanent deletion.
  Map<String, ({String type, DateTime updatedAt})>? _trashIndex;
  bool _indexLoaded = false;
  bool _projectBundleTransactionActive = false;
  String? _lastAutomaticBackupError;

  /// Decoded trash records, kept only between trash operations. Without this a
  /// delete/restore re-decrypted every trashed document.
  final Map<String, List<Object>> _trashModels = {};
  bool _trashBundleLoaded = false;

  /// Serialises trash saves with permanent deletes and restores. A full-list
  /// save that overlaps a delete could otherwise re-add the deleted item.
  Future<void> _trashOperationTail = Future<void>.value();

  /// The four monolithic planner documents are read once per session and kept
  /// here: the fallback runs for every day without its own file.
  Map<String, String>? _legacyIntentions;
  Map<String, String>? _legacyReflections;
  Map<String, List<String>>? _legacyPlans;
  Map<String, String>? _legacyTimeBlocks;

  int? _attachmentsBytes;
  int? _documentsBytes;
  int? _metadataBytes;
  int? _trashBytes;
  DateTime? _sizeCacheAt;
  static const Duration _sizeCacheLifetime = Duration(seconds: 10);

  /// Document ids that failed to load in this session (diagnostics).
  Set<String> get unreadableDocumentIds =>
      Set.unmodifiable(_unreadableDocumentIds);

  /// Why the last automatic backup did not complete, or null when it did.
  /// The Data screen uses this to stop showing a silent “stale” card.
  String? get lastAutomaticBackupError => _lastAutomaticBackupError;

  FileStorageService({StorageEngine? engine, BackupManager? backupManager}) {
    _engine = engine ?? StorageEngine();
    _backupManager = backupManager ?? BackupManager(_engine);
    _index = GlobalIndex(_engine);
  }

  @override
  Future<void> init() async {
    AppLogger().info(
      'FileStorageService initializing',
      category: LogCategory.storage,
    );
    _indexLoaded = false;
    _persistedItems.clear();
    _trashIndex = null;
    _trashModels.clear();
    _trashBundleLoaded = false;
    _invalidateStorageSizeCache();
    await _engine.init();
    _engine.onDocumentDeleted = (id) {
      _persistedItems.remove(id);
    };
    // Recover before loading the index so it never observes a half-written
    // project/template bundle as live data.
    await _recoverProjectBundleTransaction();
    await _index.load(onUnreadable: _noteUnreadable);
    await _reconcileTrashDuplicates();
    _indexLoaded = true;
    final migrated = await _engine.readString(_legacyAttachmentMigrationPath);
    if (migrated != '1') {
      await _migrateLegacyAttachmentReferences();
      // Do not mark a migration complete if some documents could not be read:
      // their legacy attachment paths were skipped and must be retried on the
      // next launch, otherwise their plaintext files stay outside the store.
      if (_unreadableDocumentIds.isEmpty) {
        await _engine.writeString(_legacyAttachmentMigrationPath, '1');
      }
    }
    await _pruneOldDailyPlans();
    AppLogger().info(
      'FileStorageService initialized (index: ${_index.count} entries)',
      category: LogCategory.storage,
    );
  }

  /// A crash between writing the trash copy and deleting the active file can
  /// leave the same id in both namespaces. Keep the newer copy: the active one
  /// wins after a restore/edit, the trash one wins after a move.
  Future<void> _reconcileTrashDuplicates() async {
    final trashIds = await _engine.listTrashIds();
    if (trashIds.isEmpty) return;
    final activeIds = await _engine.listDocumentIds();
    final duplicates = trashIds.intersection(activeIds);
    if (duplicates.isEmpty) return;

    var changed = false;
    for (final id in duplicates) {
      try {
        final trash = await _engine.loadFromTrash(id);
        final active = await _engine.loadDocument(id);
        if (trash == null || active == null) continue;
        // Equal timestamps are the normal state after a restore wrote the
        // active copy and the process died before deleting the trash copy.
        // Keep the active copy on a tie; only a strictly newer trash copy means
        // the move-to-trash won the race. Projects store their real trash move
        // time in deletedAt because their updatedAt is intentionally preserved.
        if (!_trashReconcileTime(trash).isAfter(_trashReconcileTime(active))) {
          await _engine.permanentlyDelete(id);
        } else {
          await _engine.deleteDocument(id);
          _index.remove(id);
          changed = true;
        }
      } catch (error, stack) {
        // A damaged copy must not block startup; the recovery flow can still
        // inspect both files.
        AppLogger().warning(
          'Could not reconcile duplicate trash document $id',
          category: LogCategory.storage,
          error: error,
          stack: stack,
        );
      }
    }
    if (changed) await _index.save();
    AppLogger().warning(
      'Reconciled ${duplicates.length} duplicate trash document(s)',
      category: LogCategory.storage,
    );
  }

  DateTime _trashReconcileTime(DocumentEnvelope envelope) {
    if (envelope.type == 'project') {
      final raw = envelope.data['deletedAt'];
      if (raw is String) {
        final parsed = DateTime.tryParse(raw);
        if (parsed != null) return parsed;
      }
    }
    return envelope.updatedAt;
  }

  /// Starts the daily internal backup after settings migration has completed.
  /// This keeps the settings payload and platform-secure PIN verifier in sync
  /// when an older install is first opened after the encryption upgrade.
  Future<void> createDailyInternalBackup() async {
    try {
      await _backupManager.createInternalBackup();
      _lastAutomaticBackupError = null;
    } catch (error, stack) {
      _lastAutomaticBackupError = error.toString();
      AppLogger().warning(
        'Automatic encrypted backup could not be created',
        category: LogCategory.backup,
        error: error,
        stack: stack,
      );
    }
  }

  String _newAttachmentName(String fileName) {
    final extension = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase()
        : '';
    final safeExtension = RegExp(r'^[a-z0-9]{1,10}$').hasMatch(extension)
        ? '.$extension'
        : '';
    return '${const Uuid().v4()}$safeExtension';
  }

  @override
  Future<String> saveAttachment(String fileName, List<int> bytes) async {
    if (bytes.length > IStorageService.maxAttachmentBytes) {
      throw const AttachmentTooLargeException(
        IStorageService.maxAttachmentBytes,
      );
    }
    await _ensureAttachmentBudget(bytes.length);
    final storageName = _newAttachmentName(fileName);
    final relativePath = '${StorageConfig.attachmentsDir}/$storageName';
    await _engine.writeBytes(relativePath, bytes);
    final stored = await _engine.storedFileSize(relativePath);
    if (stored != null) {
      _accountStoredAttachment(stored);
    } else {
      _invalidateStorageSizeCache();
    }
    return 'secure:$storageName';
  }

  @override
  Future<String> saveAttachmentFromFile(
    String fileName,
    String sourcePath,
  ) async {
    final source = File(sourcePath);
    final length = await source.length();
    if (length > IStorageService.maxAttachmentBytes) {
      throw const AttachmentTooLargeException(
        IStorageService.maxAttachmentBytes,
      );
    }
    await _ensureAttachmentBudget(length);
    final storageName = _newAttachmentName(fileName);
    final relativePath = '${StorageConfig.attachmentsDir}/$storageName';
    await _engine.importFile(source, relativePath);
    final stored = await _engine.storedFileSize(relativePath);
    if (stored != null) {
      _accountStoredAttachment(stored);
    } else {
      _invalidateStorageSizeCache();
    }
    return 'secure:$storageName';
  }

  /// Deletes attachments that no live or trashed record references.
  ///
  /// [liveReferencedPaths] lets the loading screen pass the paths already held
  /// by the note, diary and parking providers, so a launch does not decrypt
  /// every media document once here and again when the providers load. Without
  /// it the active records are read from storage. The trash is always read from
  /// its cache; if anything is unreadable the bytes are kept.
  ///
  /// With [createdBefore], only files last modified before that instant are
  /// deleted, so an upload that races with a background cleanup survives.
  Future<int> pruneUnreferencedAttachments({
    Set<String>? liveReferencedPaths,
    DateTime? createdBefore,
  }) async {
    if (_unreadableDocumentIds.isNotEmpty) return 0;
    final attachmentNames = await _engine.listAttachmentNames();
    if (attachmentNames.isEmpty) return 0;
    final attachmentsPath = createdBefore == null
        ? null
        : await _engine.getAttachmentsPath();
    final referenced = liveReferencedPaths == null
        ? <String>{}
        : Set<String>.from(liveReferencedPaths);
    try {
      if (liveReferencedPaths == null) {
        // The trash is not the only owner: parking photos can also be stored
        // as secure attachments, and future models may add more.
        for (final note in await loadNotes()) {
          referenced.addAll(
            note.attachments.map((attachment) => attachment.path),
          );
        }
        for (final entry in await loadDiaryEntries()) {
          referenced.addAll(entry.imagePaths);
        }
        for (final record in await loadParkingRecords()) {
          final photo = record.photoUrl;
          if (photo != null && photo.startsWith('secure:')) {
            referenced.add(photo);
          }
        }
      }
      final bundle = await loadTrashBundle();
      for (final note in bundle.notes) {
        referenced.addAll(
          note.attachments.map((attachment) => attachment.path),
        );
      }
      for (final entry in bundle.diaryEntries) {
        referenced.addAll(entry.imagePaths);
      }
    } catch (error, stack) {
      AppLogger().warning(
        'Attachment prune skipped because the trash could not be read',
        category: LogCategory.storage,
        error: error,
        stack: stack,
      );
      return 0;
    }
    if (_unreadableDocumentIds.isNotEmpty) return 0;

    var removed = 0;
    for (final name in attachmentNames) {
      if (referenced.contains('secure:$name')) continue;
      if (createdBefore != null) {
        // A file uploaded while this cleanup runs is not in the snapshot yet;
        // keep anything touched since launch for the next cleanup.
        try {
          final modified = await File(
            '$attachmentsPath${Platform.pathSeparator}$name',
          ).lastModified();
          if (!modified.isBefore(createdBefore)) continue;
        } catch (_) {
          continue;
        }
      }
      if (await _engine.deleteFile('${StorageConfig.attachmentsDir}/$name')) {
        removed++;
      }
    }
    _invalidateStorageSizeCache();
    return removed;
  }

  /// Daily plans are stored one encrypted file per day and are included in
  /// every backup. Keep two years; old journal days are not needed to restore
  /// the current planner and otherwise grow every archive forever.
  Future<void> _pruneOldDailyPlans({DateTime? now}) async {
    final current = now ?? DateTime.now();
    final todayKey =
        '${current.year.toString().padLeft(4, '0')}-'
        '${current.month.toString().padLeft(2, '0')}-'
        '${current.day.toString().padLeft(2, '0')}';
    try {
      if (await _engine.readString(_dailyPlanPrunedAtPath) == todayKey) return;
      final root = await _engine.getRootPath();
      final directory = Directory(
        '$root/${StorageConfig.metadataDir}/daily_plans',
      );
      if (!await directory.exists()) {
        await _engine.writeString(_dailyPlanPrunedAtPath, todayKey);
        return;
      }
      final cutoff = DateTime(
        current.year,
        current.month,
        current.day - _dailyPlanRetentionDays,
      );
      await for (final entity in directory.list(followLinks: false)) {
        if (entity is! File || !entity.path.endsWith('.json')) continue;
        final name = entity.uri.pathSegments.last;
        final dateKey = name.substring(0, name.length - '.json'.length);
        if (!_dailyPlanKey.hasMatch(dateKey)) continue;
        final parsed = DateTime.tryParse(dateKey);
        if (parsed == null || !parsed.isBefore(cutoff)) continue;
        await entity.delete();
      }
      await _engine.writeString(_dailyPlanPrunedAtPath, todayKey);
      _invalidateStorageSizeCache();
    } catch (error, stack) {
      // Retention is maintenance, not a startup requirement. Leave the files
      // in place and retry on the next launch.
      AppLogger().warning(
        'Could not prune old daily plans',
        category: LogCategory.storage,
        error: error,
        stack: stack,
      );
    }
  }

  void _invalidateStorageSizeCache() {
    _attachmentsBytes = null;
    _documentsBytes = null;
    _metadataBytes = null;
    _trashBytes = null;
    _sizeCacheAt = null;
  }

  /// Cached section sizes for the attachment budget. The full walk is repeated
  /// at most every [_sizeCacheLifetime]; a batch of selected files updates the
  /// attachment count itself instead of walking the store once per file.
  Future<List<int>> _storeSectionSizes() async {
    final cachedAt = _sizeCacheAt;
    final attachments = _attachmentsBytes;
    final documents = _documentsBytes;
    final metadata = _metadataBytes;
    final trash = _trashBytes;
    if (cachedAt != null &&
        attachments != null &&
        documents != null &&
        metadata != null &&
        trash != null &&
        DateTime.now().difference(cachedAt) < _sizeCacheLifetime) {
      return [attachments, documents, metadata, trash];
    }

    final sizes = await Future.wait([
      _engine.getDirectorySize(StorageConfig.attachmentsDir, strict: true),
      _engine.getDirectorySize(StorageConfig.documentsDir, strict: true),
      _engine.getDirectorySize(StorageConfig.metadataDir, strict: true),
      _engine.getDirectorySize(StorageConfig.trashDir, strict: true),
    ]);
    _attachmentsBytes = sizes[0];
    _documentsBytes = sizes[1];
    _metadataBytes = sizes[2];
    _trashBytes = sizes[3];
    _sizeCacheAt = DateTime.now();
    return sizes;
  }

  Future<void> _ensureAttachmentBudget(int incomingBytes) async {
    final sizes = await _storeSectionSizes();
    final attachments = sizes[0];
    if (attachments + incomingBytes > IStorageService.maxTotalAttachmentBytes) {
      throw const AttachmentStorageLimitException(
        IStorageService.maxTotalAttachmentBytes,
      );
    }
    // Attachments alone were capped, but documents, metadata and trash share
    // the same 128 MiB backup budget. A user could fill the store with 96 MiB
    // of photos plus notes and then be unable to export a recovery file.
    if (sizes.fold<int>(0, (total, size) => total + size) + incomingBytes >
        IStorageService.maxStoreBytesForBackup) {
      throw const AttachmentStorageLimitException(
        IStorageService.maxStoreBytesForBackup,
      );
    }
  }

  void _accountStoredAttachment(int bytes) {
    final current = _attachmentsBytes;
    if (current != null) _attachmentsBytes = current + bytes;
  }

  @override
  Future<List<int>?> loadAttachment(String securePath) =>
      _loadAttachment(securePath, IStorageService.maxAttachmentBytes);

  @override
  Future<List<int>?> loadAttachmentPreview(String securePath) =>
      _loadAttachment(securePath, IStorageService.maxAttachmentPreviewBytes);

  @override
  Future<void> decryptAttachmentToFile(
    String securePath,
    String destinationPath,
  ) async {
    final relativeName = _secureAttachmentName(securePath);
    if (relativeName == null) {
      throw const FileSystemException('Invalid secure attachment path.');
    }
    await _engine.decryptToFile(
      '${StorageConfig.attachmentsDir}/$relativeName',
      File(destinationPath),
    );
  }

  Future<List<int>?> _loadAttachment(String securePath, int maxBytes) async {
    final relativeName = _secureAttachmentName(securePath);
    if (relativeName == null) return null;
    final relativePath = '${StorageConfig.attachmentsDir}/$relativeName';
    final clearLength = await _engine.clearTextLength(relativePath);
    if (clearLength == null) return _engine.readBytes(relativePath);
    if (clearLength > maxBytes) {
      throw AttachmentTooLargeException(maxBytes);
    }
    return _engine.readBytes(relativePath);
  }

  @override
  Future<void> deleteAttachment(String securePath) async {
    final relativeName = _secureAttachmentName(securePath);
    if (relativeName == null) return;
    final relativePath = '${StorageConfig.attachmentsDir}/$relativeName';
    final stored = await _engine.storedFileSize(relativePath);
    await _engine.deleteFile(relativePath);
    if (stored != null && _attachmentsBytes != null) {
      final next = _attachmentsBytes! - stored;
      _attachmentsBytes = next < 0 ? 0 : next;
    } else {
      _invalidateStorageSizeCache();
    }
  }

  String? _secureAttachmentName(String securePath) {
    if (!securePath.startsWith('secure:')) return null;
    final name = securePath.substring('secure:'.length);
    if (name.isEmpty ||
        name.contains('/') ||
        name.contains('\\') ||
        name == '.' ||
        name == '..') {
      return null;
    }
    return name;
  }

  /// Copies legacy picker paths into the encrypted attachment store and then
  /// rewrites the affected document envelopes. Existing user-selected files
  /// outside SGI's private attachment folder are never deleted.
  Future<void> _migrateLegacyAttachmentReferences() async {
    final mediaDocumentTypes = {'note', 'diary_entry', 'parking_record'};
    final activeIds = mediaDocumentTypes.expand(_index.getIdsByType).toList();
    final activeDocuments = await _engine.loadDocumentsByIds(
      activeIds,
      onUnreadable: _noteUnreadable,
    );
    final trashDocuments = (await _engine.loadAllTrash(
      onUnreadable: _noteUnreadable,
    )).where((document) => mediaDocumentTypes.contains(document.type)).toList();
    final trashedIds = trashDocuments.map((document) => document.id).toSet();
    final pathMigrations = <String, Future<String?>>{};
    final legacyFilesToDelete = <String, File>{};
    Directory? legacyAttachmentRoot;

    Future<String?> migratePath(String path) {
      if (path.startsWith('secure:')) return Future<String?>.value();
      final uri = Uri.tryParse(path);
      if (uri?.scheme == 'http' || uri?.scheme == 'https') {
        return Future<String?>.value();
      }
      return pathMigrations.putIfAbsent(path, () async {
        late final File source;
        try {
          source = uri?.scheme == 'file' ? File.fromUri(uri!) : File(path);
          // Legacy references should point to regular files. In particular, do
          // not follow symlinks from restored metadata into unrelated storage.
          if (await FileSystemEntity.type(source.path, followLinks: false) !=
              FileSystemEntityType.file) {
            return null;
          }
        } on Object {
          // Malformed legacy paths are kept as references; they are not fatal
          // to startup and must never be interpreted as deletion authority.
          return null;
        }
        final leaf = source.uri.pathSegments.isEmpty
            ? 'attachment'
            : source.uri.pathSegments.last;
        final storageName = _newAttachmentName(leaf);
        await _engine.importFile(
          source,
          '${StorageConfig.attachmentsDir}/$storageName',
        );

        legacyAttachmentRoot ??= Directory(
          '${(await getApplicationDocumentsDirectory()).path}'
          '${Platform.pathSeparator}note_attachments',
        );
        if (await isSafeRegularFileWithinDirectory(
          source,
          legacyAttachmentRoot!,
        )) {
          legacyFilesToDelete[source.path] = source;
        }
        return 'secure:$storageName';
      });
    }

    for (final envelope in [...activeDocuments, ...trashDocuments]) {
      final data = Map<String, dynamic>.from(envelope.data);
      var changed = false;

      if (envelope.type == 'note' && data['attachments'] is List) {
        final attachments = <dynamic>[];
        for (final raw in data['attachments'] as List) {
          if (raw is! Map) {
            attachments.add(raw);
            continue;
          }
          final attachment = Map<String, dynamic>.from(raw);
          final path = attachment['path'];
          if (path is String) {
            final replacement = await migratePath(path);
            if (replacement != null) {
              attachment['path'] = replacement;
              changed = true;
            }
          }
          attachments.add(attachment);
        }
        data['attachments'] = attachments;
      } else if (envelope.type == 'diary_entry' && data['imagePaths'] is List) {
        final paths = <String>[];
        for (final raw in data['imagePaths'] as List) {
          if (raw is! String) continue;
          final replacement = await migratePath(raw);
          paths.add(replacement ?? raw);
          if (replacement != null) changed = true;
        }
        data['imagePaths'] = paths;
      } else if (envelope.type == 'parking_record' &&
          data['photoUrl'] is String) {
        final replacement = await migratePath(data['photoUrl'] as String);
        if (replacement != null) {
          data['photoUrl'] = replacement;
          changed = true;
        }
      }

      if (!changed) continue;
      final migrated = DocumentEnvelope(
        id: envelope.id,
        type: envelope.type,
        createdAt: envelope.createdAt,
        updatedAt: envelope.updatedAt,
        data: data,
      );
      if (trashedIds.contains(envelope.id)) {
        await _engine.writeBytes(
          '${StorageConfig.trashDir}/${envelope.id}.json',
          utf8.encode(jsonEncode(migrated.toJson())),
        );
      } else {
        await _engine.saveDocument(migrated);
      }
    }

    // Only remove a legacy file after every referencing record was durably
    // rewritten. If a migration fails, the original remains recoverable.
    for (final file in legacyFilesToDelete.values) {
      if (await file.exists()) await file.delete();
    }
  }

  /// Loads only the documents of [type] by consulting the global index, so a
  /// list load costs one read per document of that type instead of scanning and
  /// parsing the whole store. Falls back to a full scan while the index is not
  /// populated (fresh install, index file removed by hand).
  void _noteUnreadable(String id, Object error) {
    _unreadableDocumentIds.add(id);
    AppLogger().warning(
      'Skipped unreadable document $id',
      category: LogCategory.storage,
      error: error,
    );
  }

  Future<List<DocumentEnvelope>> _loadDocumentsOfType(String type) async {
    if (_index.count == 0) {
      return _engine.loadDocumentsByType(type, onUnreadable: _noteUnreadable);
    }
    return _engine.loadDocumentsByIds(
      _index.getIdsByType(type),
      onUnreadable: _noteUnreadable,
    );
  }

  /// Maps stored documents to models, skipping (and logging) the documents
  /// whose payload cannot be deserialized.
  ///
  /// One unreadable document used to abort the whole load: the provider never
  /// reached `isLoaded`, so the app stayed on the loading screen forever and
  /// the user could not even reach settings to restore a backup. Skipping the
  /// damaged document keeps the rest of the data available, and the log entry
  /// names it so it can be inspected.
  List<T> _mapDocuments<T>(
    String type,
    Iterable<DocumentEnvelope> envelopes,
    T Function(Map<String, dynamic> json) fromJson, {
    bool seedPersistedItems = false,
  }) {
    final items = <T>[];
    var skipped = 0;
    for (final envelope in envelopes) {
      try {
        final item = fromJson(envelope.data);
        // Only a document that parsed cleanly counts as persisted: a broken
        // one stays on disk untouched and must be rewritten by the next save.
        if (seedPersistedItems) _persistedItems[envelope.id] = item;
        items.add(item);
      } catch (error) {
        skipped++;
        _unreadableDocumentIds.add(envelope.id);
        AppLogger().warning(
          'Could not read $type document ${envelope.id}: $error',
          category: LogCategory.storage,
        );
      }
    }
    if (skipped > 0) {
      AppLogger().warning(
        'Skipped $skipped unreadable $type document(s)',
        category: LogCategory.storage,
      );
    }
    return items;
  }

  /// [_mapDocuments] for the active collections. Seeding here lets the next
  /// bulk save skip unchanged instances; without it the first save after
  /// every restart re-encoded and re-hashed every unchanged document.
  /// Trash loads must not seed: a trash document's id can collide with a live
  /// id, and the trash bundle is read-only context for this session.
  List<T> _mapActiveDocuments<T>(
    String type,
    Iterable<DocumentEnvelope> envelopes,
    T Function(Map<String, dynamic> json) fromJson,
  ) => _mapDocuments(type, envelopes, fromJson, seedPersistedItems: true);

  /// Waits for a pending debounced index write, so a closing session never
  /// leaves the index half-written.
  Future<void> flushIndex() => _index.save();

  /// Re-reads the global index from disk. Call it after the documents or
  /// metadata directories are replaced from the outside (backup restore) so
  /// type-scoped loads and deletion diffing keep matching the store.
  Future<void> reloadIndex() async {
    _engine.forgetWrittenState();
    _persistedItems.clear();
    _trashIndex = null;
    _trashModels.clear();
    _trashBundleLoaded = false;
    _legacyIntentions = null;
    _legacyReflections = null;
    _legacyPlans = null;
    _legacyTimeBlocks = null;
    _invalidateStorageSizeCache();
    // A restore may repair documents this service previously skipped. Start
    // this pass with an empty set so the callback can repopulate it.
    _unreadableDocumentIds.clear();
    await _index.load(onUnreadable: _noteUnreadable);
    AppLogger().info(
      'FileStorageService index reloaded (${_index.count} entries)',
      category: LogCategory.storage,
    );
  }

  @override
  Future<void> emptyTrash() async {
    await _exclusiveTrash(() async {
      await _engine.emptyTrash();
      _trashIndex = {};
      _trashModels.clear();
      _trashBundleLoaded = true;
      _invalidateStorageSizeCache();
    });
    // Notify after releasing the queue: the listener may purge expired items,
    // which enqueues permanent deletes behind the current operation.
    await _notifyTrashChanged();
  }

  @override
  Future<void> clearAll() async {
    AppLogger().info(
      'FileStorageService clearing all data',
      category: LogCategory.storage,
    );
    await _engine.clearAll();
    await _index.clear();
    _unreadableDocumentIds.clear();
    _persistedItems.clear();
    _trashIndex = null;
    _trashModels.clear();
    _trashBundleLoaded = false;
    _legacyIntentions = null;
    _legacyReflections = null;
    _legacyPlans = null;
    _legacyTimeBlocks = null;
    _invalidateStorageSizeCache();
    _lastAutomaticBackupError = null;
    await _notifyTrashChanged();
    AppLogger().info(
      'FileStorageService clearAll complete',
      category: LogCategory.storage,
    );
  }

  // ---------------------------------------------------------------------------
  // Tasks
  // ---------------------------------------------------------------------------

  @override
  Future<List<Task>> loadTasks() async {
    final envelopes = await _loadDocumentsOfType('task');
    AppLogger().info(
      'Loaded ${envelopes.length} tasks',
      category: LogCategory.storage,
    );
    return _mapActiveDocuments('task', envelopes, Task.fromJson);
  }

  @override
  Future<void> saveTasks(List<Task> tasks) async {
    // Tasks are split between active and archived lists that share the same
    // 'task' document type. Deletion of missing ids must not be derived from
    // a single list, or each save would delete the tasks of the other list.
    await _saveBrainItems(
      items: tasks,
      type: 'task',
      getId: (t) => t.id,
      getCreatedAt: (t) => t.createdAt,
      getUpdatedAt: (t) => t.updatedAt,
      getTitle: (t) => t.title,
      deleteMissing: false,
    );
  }

  // ---------------------------------------------------------------------------
  // Trash Tasks
  // ---------------------------------------------------------------------------

  @override
  Future<List<Task>> loadTrashTasks() async {
    return _loadTrashModels('task', Task.fromJson);
  }

  @override
  Future<void> saveTrashTasks(List<Task> tasks) async {
    await _saveTrashItems(
      items: tasks,
      type: 'task',
      getId: (task) => task.id,
      getCreatedAt: (task) => task.createdAt,
      getUpdatedAt: (task) => task.updatedAt,
      toJson: (task) => task.toJson(),
    );
  }

  // ---------------------------------------------------------------------------
  // Projects
  // ---------------------------------------------------------------------------

  @override
  Future<List<Project>> loadProjects() async {
    final envelopes = await _loadDocumentsOfType('project');
    AppLogger().info(
      'Loaded ${envelopes.length} projects',
      category: LogCategory.storage,
    );
    return _mapActiveDocuments('project', envelopes, Project.fromJson);
  }

  @override
  Future<void> saveProjects(List<Project> projects) async {
    await _saveBrainItems(
      items: projects,
      type: 'project',
      getId: (p) => p.id,
      getCreatedAt: (p) => p.createdAt,
      getUpdatedAt: (p) => p.updatedAt,
      getTitle: (p) => p.title,
    );
  }

  /// Writes a project and its initial tasks as a recoverable transaction.
  /// Documents and the index are persisted before the journal is marked
  /// committed. A crash before that marker causes startup to remove every id
  /// in the bundle before the index is loaded.
  @override
  Future<void> saveProjectBundleAtomically(
    Project project,
    List<Task> tasks,
  ) async {
    if (!_indexLoaded) {
      throw StateError('FileStorageService.init must complete before use.');
    }
    if (_projectBundleTransactionActive) {
      throw StateError('A project bundle transaction is already in progress.');
    }

    _projectBundleTransactionActive = true;
    try {
      await _recoverProjectBundleTransaction();

      final taskIds = tasks.map((task) => task.id).toList();
      final documentIds = <String>[project.id, ...taskIds];
      if (tasks.isEmpty ||
          documentIds.any((id) => !_safeBundleId.hasMatch(id)) ||
          documentIds.toSet().length != documentIds.length ||
          project.taskIds.toSet().length != project.taskIds.length ||
          !taskIds.every(project.taskIds.contains) ||
          tasks.any((task) => task.projectId != project.id)) {
        throw ArgumentError('Invalid project task bundle.');
      }

      for (final id in documentIds) {
        if (_index.get(id) != null || await _engine.loadDocument(id) != null) {
          throw StateError('A project bundle identifier already exists.');
        }
      }

      final documents = <DocumentEnvelope>[
        DocumentEnvelope(
          id: project.id,
          type: 'project',
          createdAt: project.createdAt,
          updatedAt: project.updatedAt,
          data: project.toJson(),
        ),
        ...tasks.map(
          (task) => DocumentEnvelope(
            id: task.id,
            type: 'task',
            createdAt: task.createdAt,
            updatedAt: task.updatedAt,
            data: task.toJson(),
          ),
        ),
      ];

      await _writeProjectBundleJournal('prepared', documentIds);
      var committed = false;
      try {
        for (final document in documents) {
          final wrote = await _engine.saveDocument(document);
          if (!wrote) {
            final existing = await _engine.loadDocument(document.id);
            if (existing == null ||
                jsonEncode(existing.toJson()) !=
                    jsonEncode(document.toJson())) {
              throw StateError('A project bundle document was not persisted.');
            }
          }
        }

        for (final document in documents) {
          _index.upsert(
            IndexEntry(
              id: document.id,
              type: document.type,
              title: (document.data['title'] as String?) ?? document.id,
              createdAt: document.createdAt,
              updatedAt: document.updatedAt,
            ),
          );
        }
        await _index.save();
        await _writeProjectBundleJournal('committed', documentIds);
        committed = true;
      } catch (error, stack) {
        _ProjectBundleJournal? journal;
        try {
          journal = await _readProjectBundleJournal();
        } catch (inspectionError, inspectionStack) {
          AppLogger().error(
            'Project bundle outcome could not be verified; preserving stored data for recovery',
            error: inspectionError,
            stack: inspectionStack,
            category: LogCategory.storage,
          );
          Error.throwWithStackTrace(
            StorageRecoveryRequiredException(
              'A project could not be saved safely. Reopen SGI to recover the pending transaction.',
              cause: inspectionError,
              path: _projectBundleJournalPath,
            ),
            inspectionStack,
          );
        }

        if (journal?.state == 'committed') {
          // The atomic journal replacement may have succeeded just before the
          // filesystem reported an error. The complete bundle and index are
          // already durable, so treat that state as committed.
          committed = true;
          AppLogger().warning(
            'Project bundle commit marker was written despite a reported write error',
            category: LogCategory.storage,
            error: error,
            stack: stack,
          );
        } else {
          try {
            await _rollbackProjectBundleDocuments(documentIds);
          } catch (rollbackError, rollbackStack) {
            AppLogger().error(
              'Project bundle rollback is incomplete; startup recovery is required',
              error: rollbackError,
              stack: rollbackStack,
              category: LogCategory.storage,
            );
            Error.throwWithStackTrace(
              StorageRecoveryRequiredException(
                'A project could not be rolled back safely. Reopen SGI to recover the pending transaction.',
                cause: rollbackError,
                path: _projectBundleJournalPath,
              ),
              rollbackStack,
            );
          }
          await _deleteProjectBundleJournalBestEffort();
          Error.throwWithStackTrace(error, stack);
        }
      }

      if (committed) await _deleteProjectBundleJournalBestEffort();
    } finally {
      _projectBundleTransactionActive = false;
    }
  }

  Future<void> _recoverProjectBundleTransaction() async {
    try {
      final journal = await _readProjectBundleJournal();
      if (journal == null) return;

      if (journal.state == 'prepared') {
        await _rollbackProjectBundleDocuments(journal.documentIds);
        AppLogger().warning(
          'Recovered an interrupted project bundle transaction',
          category: LogCategory.storage,
        );
      }
      await _deleteProjectBundleJournalBestEffort();
    } catch (error, stack) {
      if (error is StorageRecoveryRequiredException) {
        Error.throwWithStackTrace(error, stack);
      }
      Error.throwWithStackTrace(
        StorageRecoveryRequiredException(
          'A pending project transaction could not be recovered safely.',
          cause: error,
          path: _projectBundleJournalPath,
        ),
        stack,
      );
    }
  }

  Future<_ProjectBundleJournal?> _readProjectBundleJournal() async {
    final raw = await _engine.readString(_projectBundleJournalPath);
    if (raw == null) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic> || decoded['version'] != 1) {
        throw const FormatException('Unsupported project transaction journal.');
      }
      final state = decoded['state'];
      final rawIds = decoded['documentIds'];
      if ((state != 'prepared' && state != 'committed') || rawIds is! List) {
        throw const FormatException('Invalid project transaction journal.');
      }
      final ids = rawIds.cast<String>().toList();
      if (ids.length < 2 ||
          ids.toSet().length != ids.length ||
          ids.any((id) => !_safeBundleId.hasMatch(id))) {
        throw const FormatException(
          'Invalid project transaction document ids.',
        );
      }
      return _ProjectBundleJournal(state: state as String, documentIds: ids);
    } catch (error, stack) {
      Error.throwWithStackTrace(
        StorageRecoveryRequiredException(
          'A pending project transaction could not be read safely.',
          cause: error,
          path: _projectBundleJournalPath,
        ),
        stack,
      );
    }
  }

  Future<void> _writeProjectBundleJournal(
    String state,
    List<String> documentIds,
  ) async {
    await _engine.writeString(
      _projectBundleJournalPath,
      jsonEncode({'version': 1, 'state': state, 'documentIds': documentIds}),
    );
  }

  Future<void> _rollbackProjectBundleDocuments(List<String> documentIds) async {
    for (final id in documentIds) {
      await _engine.deleteDocument(id);
      if (await _engine.loadDocument(id) != null) {
        throw StateError('Could not remove a project bundle document.');
      }
      _unreadableDocumentIds.remove(id);
      if (_indexLoaded) _index.remove(id);
    }
    if (_indexLoaded) await _index.save();
  }

  Future<void> _deleteProjectBundleJournalBestEffort() async {
    try {
      await _engine.deleteFile(_projectBundleJournalPath);
      if (await _engine.exists(_projectBundleJournalPath)) {
        throw StateError('Could not remove the project transaction journal.');
      }
    } catch (error, stack) {
      // A committed marker is safe to leave behind: the next startup will
      // validate it and retry cleanup. A prepared marker is also idempotent
      // after rollback and will be replayed before loading the index.
      AppLogger().warning(
        'Project bundle journal cleanup will be retried later',
        category: LogCategory.storage,
        error: error,
        stack: stack,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Trash Projects
  // ---------------------------------------------------------------------------

  @override
  Future<List<Project>> loadTrashProjects() async {
    return _loadTrashModels('project', Project.fromJson);
  }

  @override
  Future<void> saveTrashProjects(List<Project> projects) async {
    await _saveTrashItems(
      items: projects,
      type: 'project',
      getId: (project) => project.id,
      getCreatedAt: (project) => project.createdAt,
      getUpdatedAt: (project) => project.updatedAt,
      toJson: (project) => project.toJson(),
    );
  }

  // ---------------------------------------------------------------------------
  // Notes
  // ---------------------------------------------------------------------------

  @override
  Future<List<Note>> loadNotes() async {
    final envelopes = await _loadDocumentsOfType('note');
    AppLogger().info(
      'Loaded ${envelopes.length} notes',
      category: LogCategory.storage,
    );
    return _mapActiveDocuments('note', envelopes, Note.fromJson);
  }

  @override
  Future<void> saveNotes(List<Note> notes) async {
    await _saveBrainItems(
      items: notes,
      type: 'note',
      getId: (n) => n.id,
      getCreatedAt: (n) => n.createdAt,
      getUpdatedAt: (n) => n.updatedAt,
      getTitle: (n) => n.title,
    );
  }

  // ---------------------------------------------------------------------------
  // Trash Notes
  // ---------------------------------------------------------------------------

  @override
  Future<List<Note>> loadTrashNotes() async {
    return _loadTrashModels('note', Note.fromJson);
  }

  @override
  Future<void> saveTrashNotes(List<Note> notes) async {
    await _saveTrashItems(
      items: notes,
      type: 'note',
      getId: (note) => note.id,
      getCreatedAt: (note) => note.createdAt,
      getUpdatedAt: (note) => note.updatedAt,
      toJson: (note) => note.toJson(),
    );
  }

  // ---------------------------------------------------------------------------
  // Notebooks
  // ---------------------------------------------------------------------------

  @override
  Future<List<NotebookInfo>> loadNotebooks() async {
    final envelopes = await _loadDocumentsOfType('notebook_info');
    return _mapActiveDocuments(
      'notebook_info',
      envelopes,
      NotebookInfo.fromJson,
    );
  }

  @override
  Future<void> saveNotebooks(List<NotebookInfo> notebooks) async {
    final snapshot = List<NotebookInfo>.of(notebooks);
    final existingIds = _index.getIdsByType('notebook_info').toSet();
    final newIds = snapshot.map((n) => _notebookId(n.name)).toSet();
    // A notebook whose document could not be read is absent from `notebooks`,
    // but deleting it now would destroy the only copy of its name and order.
    existingIds.removeAll(_unreadableDocumentIds);

    final now = DateTime.now();
    for (final notebook in snapshot) {
      final id = _notebookId(notebook.name);
      if (identical(_persistedItems[id], notebook)) continue;
      final previous = _index.get(id);
      final envelope = DocumentEnvelope(
        id: id,
        type: 'notebook_info',
        createdAt: previous?.createdAt ?? now,
        updatedAt: now,
        data: notebook.toJson(),
      );
      await _engine.saveDocument(envelope);
      _index.upsert(
        IndexEntry(
          id: id,
          type: 'notebook_info',
          title: notebook.name,
          createdAt: previous?.createdAt ?? now,
          updatedAt: now,
        ),
      );
      _persistedItems[id] = notebook;
    }

    // Delete the old documents only after their replacements are on disk, so
    // an interrupted migration cannot leave the user without notebooks.
    for (final id in existingIds.difference(newIds)) {
      await _engine.deleteDocument(id);
      _index.remove(id);
      _persistedItems.remove(id);
    }

    _invalidateStorageSizeCache();
    await _index.save();
  }

  /// Notebook names are not unique after sanitizing ("A/B" and "A_B" both
  /// become "a_b"), so the exact name is hashed into the document id. The
  /// readable part is bounded so a long name cannot exceed the platform
  /// filename limit; the hash still distinguishes names that share a prefix.
  String _notebookId(String name) {
    final sanitized = _sanitizeId(name);
    final bounded = sanitized.length > 64
        ? sanitized.substring(0, 64)
        : sanitized;
    return 'notebook_${bounded}_${_nameHash(name)}';
  }

  String _nameHash(String name) {
    final digest = const DartSha256().hashSync(utf8.encode(name)).bytes;
    return digest
        .take(8)
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  String _sanitizeId(String value) {
    return value
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_\-]'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
  }

  // ---------------------------------------------------------------------------
  // Goals
  // ---------------------------------------------------------------------------

  @override
  Future<List<Goal>> loadGoals() async {
    final envelopes = await _loadDocumentsOfType('goal');
    AppLogger().info(
      'Loaded ${envelopes.length} goals',
      category: LogCategory.storage,
    );
    return _mapActiveDocuments('goal', envelopes, Goal.fromJson);
  }

  @override
  Future<void> saveGoals(List<Goal> goals) async {
    await _saveBrainItems(
      items: goals,
      type: 'goal',
      getId: (g) => g.id,
      getCreatedAt: (g) => g.createdAt,
      getUpdatedAt: (g) => g.updatedAt,
      getTitle: (g) => g.title,
    );
  }

  // ---------------------------------------------------------------------------
  // Trash Goals
  // ---------------------------------------------------------------------------

  @override
  Future<List<Goal>> loadTrashGoals() async {
    return _loadTrashModels('goal', Goal.fromJson);
  }

  @override
  Future<void> saveTrashGoals(List<Goal> goals) async {
    await _saveTrashItems(
      items: goals,
      type: 'goal',
      getId: (goal) => goal.id,
      getCreatedAt: (goal) => goal.createdAt,
      getUpdatedAt: (goal) => goal.updatedAt,
      toJson: (goal) => goal.toJson(),
    );
  }

  @override
  Future<List<FinanceTransaction>> loadTrashFinanceTransactions() async {
    return _loadTrashModels('finance_transaction', FinanceTransaction.fromJson);
  }

  @override
  Future<void> saveTrashFinanceTransactions(
    List<FinanceTransaction> transactions,
  ) async {
    await _saveTrashItems(
      items: transactions,
      type: 'finance_transaction',
      getId: (transaction) => transaction.id,
      getCreatedAt: (transaction) => transaction.createdAt,
      getUpdatedAt: (transaction) => transaction.updatedAt,
      toJson: (transaction) => transaction.toJson(),
    );
  }

  @override
  Future<List<Book>> loadTrashBooks() async {
    return _loadTrashModels('book', Book.fromJson);
  }

  @override
  Future<void> saveTrashBooks(List<Book> books) async {
    await _saveTrashItems(
      items: books,
      type: 'book',
      getId: (book) => book.id,
      getCreatedAt: (book) => book.createdAt,
      getUpdatedAt: (book) => book.updatedAt,
      toJson: (book) => book.toJson(),
    );
  }

  @override
  Future<List<MediaItem>> loadTrashMediaItems() async {
    return _loadTrashModels('media_item', MediaItem.fromJson);
  }

  @override
  Future<void> saveTrashMediaItems(List<MediaItem> items) async {
    await _saveTrashItems(
      items: items,
      type: 'media_item',
      getId: (item) => item.id,
      getCreatedAt: (item) => item.createdAt,
      getUpdatedAt: (item) => item.updatedAt,
      toJson: (item) => item.toJson(),
    );
  }

  @override
  Future<List<GameItem>> loadTrashGameItems() async {
    return _loadTrashModels('game_item', GameItem.fromJson);
  }

  @override
  Future<void> saveTrashGameItems(List<GameItem> items) async {
    await _saveTrashItems(
      items: items,
      type: 'game_item',
      getId: (item) => item.id,
      getCreatedAt: (item) => item.createdAt,
      getUpdatedAt: (item) => item.updatedAt,
      toJson: (item) => item.toJson(),
    );
  }

  @override
  Future<List<DiaryEntry>> loadTrashDiaryEntries() async {
    return _loadTrashModels('diary_entry', DiaryEntry.fromJson);
  }

  @override
  Future<void> saveTrashDiaryEntries(List<DiaryEntry> entries) async {
    await _saveTrashItems(
      items: entries,
      type: 'diary_entry',
      getId: (entry) => entry.id,
      getCreatedAt: (entry) => entry.createdAt,
      getUpdatedAt: (entry) => entry.updatedAt,
      toJson: (entry) => entry.toJson(),
    );
  }

  @override
  Future<
    ({
      List<Task> tasks,
      List<Project> projects,
      List<Note> notes,
      List<Goal> goals,
      List<FinanceTransaction> financeTransactions,
      List<Book> books,
      List<MediaItem> mediaItems,
      List<GameItem> gameItems,
      List<DiaryEntry> diaryEntries,
    })
  >
  loadTrashBundle() async {
    if (_trashBundleLoaded) {
      List<T> cached<T>(String type) =>
          List<T>.from(_trashModels[type] ?? const <Object>[]);
      return (
        tasks: cached<Task>('task'),
        projects: cached<Project>('project'),
        notes: cached<Note>('note'),
        goals: cached<Goal>('goal'),
        financeTransactions: cached<FinanceTransaction>('finance_transaction'),
        books: cached<Book>('book'),
        mediaItems: cached<MediaItem>('media_item'),
        gameItems: cached<GameItem>('game_item'),
        diaryEntries: cached<DiaryEntry>('diary_entry'),
      );
    }
    // The trash screen needs every supported collection at once. Reading the
    // trash directory once avoids decrypting every document eight times.
    final envelopes = await _engine.loadAllTrash(onUnreadable: _noteUnreadable);
    _trashModels.clear();
    List<T> ofType<T>(String type, T Function(Map<String, dynamic>) fromJson) {
      final items = _mapDocuments(
        type,
        envelopes.where((envelope) => envelope.type == type),
        fromJson,
      );
      _trashModels[type] = List<Object>.from(items);
      return items;
    }

    final bundle = (
      tasks: ofType('task', Task.fromJson),
      projects: ofType('project', Project.fromJson),
      notes: ofType('note', Note.fromJson),
      goals: ofType('goal', Goal.fromJson),
      financeTransactions: ofType(
        'finance_transaction',
        FinanceTransaction.fromJson,
      ),
      books: ofType('book', Book.fromJson),
      mediaItems: ofType('media_item', MediaItem.fromJson),
      gameItems: ofType('game_item', GameItem.fromJson),
      diaryEntries: ofType('diary_entry', DiaryEntry.fromJson),
    );
    _trashBundleLoaded = true;
    return bundle;
  }

  void _removeTrashModel(String id) {
    for (final list in _trashModels.values) {
      list.removeWhere((item) => (item as dynamic).id == id);
    }
    _trashIndex?.remove(id);
  }

  @override
  Future<void> deleteActiveDocument(String id) async {
    await _engine.deleteDocument(id);
    _index.remove(id);
    _persistedItems.remove(id);
    _unreadableDocumentIds.remove(id);
    _invalidateStorageSizeCache();
    _index.scheduleSave();
  }

  @override
  Future<void> deleteTrashDocument(String id) async {
    await _exclusiveTrash(() async {
      if (!_indexLoaded) {
        throw StateError(
          'Trash cannot be changed before storage initialization.',
        );
      }
      await _engine.permanentlyDelete(id);
      _removeTrashModel(id);
      _index.remove(id);
      _unreadableDocumentIds.remove(id);
      _invalidateStorageSizeCache();
      _index.scheduleSave();
    });
    await _notifyTrashChanged();
  }

  @override
  Future<void> restoreDocumentFromTrash(
    String id, {
    required String expectedType,
  }) async {
    await _exclusiveTrash(() async {
      if (!_indexLoaded) {
        throw StateError(
          'Trash cannot be restored before storage initialization.',
        );
      }

      final trashedDocument = await _engine.loadFromTrash(id);
      final document = trashedDocument ?? await _engine.loadDocument(id);
      if (document == null || document.type != expectedType) {
        throw StorageRecoveryRequiredException(
          'The requested trash document is missing or has an unexpected type.',
        );
      }

      // Write the active path and index before deleting the trash copy. A crash
      // or index failure therefore leaves a readable recovery copy in the trash.
      await _engine.saveDocument(document);
      final rawTitle =
          document.data['title'] ??
          document.data['name'] ??
          document.data['label'];
      _index.upsert(
        IndexEntry(
          id: document.id,
          type: document.type,
          title: rawTitle is String ? rawTitle : expectedType,
          createdAt: document.createdAt,
          updatedAt: document.updatedAt,
        ),
      );
      await _index.save();
      if (trashedDocument != null) {
        await _engine.permanentlyDelete(id);
        _removeTrashModel(id);
      }
      _invalidateStorageSizeCache();
      AppLogger().info(
        'Restored $expectedType document from trash',
        category: LogCategory.storage,
        zone: LogZone.trash,
      );
    });
    await _notifyTrashChanged();
  }

  // ---------------------------------------------------------------------------
  // Tags
  // ---------------------------------------------------------------------------

  @override
  Future<List<Tag>> loadTags() async {
    final envelopes = await _loadDocumentsOfType('tag');
    return _mapActiveDocuments('tag', envelopes, Tag.fromJson);
  }

  @override
  Future<void> saveTags(List<Tag> tags) async {
    final now = DateTime.now();
    await _saveBrainItems<Tag>(
      items: tags,
      type: 'tag',
      getId: (tag) => tag.id,
      getCreatedAt: (tag) => _index.get(tag.id)?.createdAt ?? now,
      getUpdatedAt: (_) => now,
      getTitle: (tag) => tag.name,
    );
    await _index.save();
  }

  // ---------------------------------------------------------------------------
  // Diary Entries
  // ---------------------------------------------------------------------------

  @override
  Future<List<DiaryEntry>> loadDiaryEntries() async {
    final envelopes = await _loadDocumentsOfType('diary_entry');
    return _mapActiveDocuments('diary_entry', envelopes, DiaryEntry.fromJson);
  }

  @override
  Future<void> saveDiaryEntries(List<DiaryEntry> entries) async {
    await _saveBrainItems(
      items: entries,
      type: 'diary_entry',
      getId: (e) => e.id,
      getCreatedAt: (e) => e.createdAt,
      getUpdatedAt: (e) => e.updatedAt,
      getTitle: (e) => e.title,
    );
  }

  // ---------------------------------------------------------------------------
  // Finance Transactions
  // ---------------------------------------------------------------------------

  @override
  Future<List<FinanceTransaction>> loadFinanceTransactions() async {
    final envelopes = await _loadDocumentsOfType('finance_transaction');
    return _mapActiveDocuments(
      'finance_transaction',
      envelopes,
      FinanceTransaction.fromJson,
    );
  }

  @override
  Future<void> saveFinanceTransactions(
    List<FinanceTransaction> transactions,
  ) async {
    await _saveBrainItems(
      items: transactions,
      type: 'finance_transaction',
      getId: (t) => t.id,
      getCreatedAt: (t) => t.createdAt,
      getUpdatedAt: (t) => t.updatedAt,
      getTitle: (t) => t.description.isNotEmpty ? t.description : t.id,
    );
  }

  // ---------------------------------------------------------------------------
  // Finance Categories
  // ---------------------------------------------------------------------------

  @override
  Future<List<FinanceCategoryModel>> loadFinanceCategories() async {
    final envelopes = await _loadDocumentsOfType('finance_category');
    return _mapActiveDocuments(
      'finance_category',
      envelopes,
      FinanceCategoryModel.fromJson,
    );
  }

  @override
  Future<void> saveFinanceCategories(
    List<FinanceCategoryModel> categories,
  ) async {
    await _saveBrainItems(
      items: categories,
      type: 'finance_category',
      getId: (c) => c.id,
      getCreatedAt: (c) => c.createdAt,
      getUpdatedAt: (c) => c.updatedAt,
      getTitle: (c) => c.name,
    );
  }

  // ---------------------------------------------------------------------------
  // Monthly Budgets
  // ---------------------------------------------------------------------------

  @override
  Future<List<MonthlyBudget>> loadMonthlyBudgets() async {
    final envelopes = await _loadDocumentsOfType('monthly_budget');
    return _mapActiveDocuments(
      'monthly_budget',
      envelopes,
      MonthlyBudget.fromJson,
    );
  }

  @override
  Future<void> saveMonthlyBudgets(List<MonthlyBudget> budgets) async {
    await _saveBrainItems(
      items: budgets,
      type: 'monthly_budget',
      getId: (b) => b.id,
      getCreatedAt: (b) => b.createdAt,
      getUpdatedAt: (b) => b.updatedAt,
      getTitle: (b) => '${b.month}/${b.year}',
    );
  }

  // ---------------------------------------------------------------------------
  // Finance Assets
  // ---------------------------------------------------------------------------

  @override
  Future<List<FinanceAsset>> loadFinanceAssets() async {
    final envelopes = await _loadDocumentsOfType('finance_asset');
    return _mapActiveDocuments(
      'finance_asset',
      envelopes,
      FinanceAsset.fromJson,
    );
  }

  @override
  Future<void> saveFinanceAssets(List<FinanceAsset> assets) async {
    await _saveBrainItems(
      items: assets,
      type: 'finance_asset',
      getId: (asset) => asset.id,
      getCreatedAt: (asset) => asset.createdAt,
      getUpdatedAt: (asset) => asset.updatedAt,
      getTitle: (asset) => asset.name,
    );
  }

  // ---------------------------------------------------------------------------
  // Patrimony snapshot
  // ---------------------------------------------------------------------------

  @override
  Future<PatrimonySnapshot?> loadPatrimonySnapshot() async {
    final envelopes = await _loadDocumentsOfType('finance_patrimony');
    final snapshots = _mapActiveDocuments(
      'finance_patrimony',
      envelopes,
      PatrimonySnapshot.fromJson,
    );
    if (snapshots.isEmpty) return null;
    // A stale duplicate must not decide the cutoff: keep the newest valuation.
    snapshots.sort((a, b) => b.valuedAt.compareTo(a.valuedAt));
    return snapshots.first;
  }

  @override
  Future<void> savePatrimonySnapshot(PatrimonySnapshot snapshot) async {
    await _saveBrainItems(
      items: [snapshot],
      type: 'finance_patrimony',
      getId: (item) => item.id,
      getCreatedAt: (item) => item.createdAt,
      getUpdatedAt: (item) => item.updatedAt,
      getTitle: (_) => 'patrimony',
    );
  }

  // ---------------------------------------------------------------------------
  // Recurring Transactions
  // ---------------------------------------------------------------------------

  @override
  Future<List<RecurringTransaction>> loadRecurringTransactions() async {
    final envelopes = await _loadDocumentsOfType('finance_recurring');
    return _mapActiveDocuments(
      'finance_recurring',
      envelopes,
      RecurringTransaction.fromJson,
    );
  }

  @override
  Future<void> saveRecurringTransactions(
    List<RecurringTransaction> recurring,
  ) async {
    await _saveBrainItems(
      items: recurring,
      type: 'finance_recurring',
      getId: (r) => r.id,
      getCreatedAt: (r) => r.createdAt,
      getUpdatedAt: (r) => r.updatedAt,
      getTitle: (r) => r.description.isNotEmpty ? r.description : r.category,
    );
  }

  // ---------------------------------------------------------------------------
  // Events
  // ---------------------------------------------------------------------------

  @override
  Future<List<Event>> loadEvents() async {
    final envelopes = await _loadDocumentsOfType('event');
    return _mapActiveDocuments('event', envelopes, Event.fromJson);
  }

  @override
  Future<void> saveEvents(List<Event> events) async {
    await _saveBrainItems(
      items: events,
      type: 'event',
      getId: (e) => e.id,
      getCreatedAt: (e) => e.createdAt,
      getUpdatedAt: (e) => e.updatedAt,
      getTitle: (e) => e.title,
    );
  }

  // ---------------------------------------------------------------------------
  // Event Type Configs
  // ---------------------------------------------------------------------------

  @override
  Future<List<EventTypeConfig>> loadEventTypeConfigs() async {
    final envelopes = await _loadDocumentsOfType('event_type_config');
    return _mapActiveDocuments(
      'event_type_config',
      envelopes,
      EventTypeConfig.fromJson,
    );
  }

  @override
  Future<void> saveEventTypeConfigs(List<EventTypeConfig> configs) async {
    final now = DateTime.now();
    await _saveBrainItems<EventTypeConfig>(
      items: configs,
      type: 'event_type_config',
      getId: (config) => config.id,
      getCreatedAt: (config) => _index.get(config.id)?.createdAt ?? now,
      getUpdatedAt: (_) => now,
      getTitle: (config) => config.name,
    );
    await _index.save();
  }

  // ---------------------------------------------------------------------------
  // Trips
  // ---------------------------------------------------------------------------

  @override
  Future<List<Trip>> loadTrips() async {
    final envelopes = await _loadDocumentsOfType('trip');
    return _mapActiveDocuments('trip', envelopes, Trip.fromJson);
  }

  @override
  Future<void> saveTrips(List<Trip> trips) async {
    await _saveBrainItems(
      items: trips,
      type: 'trip',
      getId: (t) => t.id,
      getCreatedAt: (t) => t.createdAt,
      getUpdatedAt: (t) => t.updatedAt,
      getTitle: (t) => t.title,
    );
  }

  // ---------------------------------------------------------------------------
  // Parking Records
  // ---------------------------------------------------------------------------

  @override
  Future<List<ParkingRecord>> loadParkingRecords() async {
    final envelopes = await _loadDocumentsOfType('parking_record');
    return _mapActiveDocuments(
      'parking_record',
      envelopes,
      ParkingRecord.fromJson,
    );
  }

  @override
  Future<void> saveParkingRecords(List<ParkingRecord> records) async {
    await _saveBrainItems(
      items: records,
      type: 'parking_record',
      getId: (r) => r.id,
      getCreatedAt: (r) => r.createdAt,
      getUpdatedAt: (r) => r.updatedAt,
      getTitle: (r) => r.address.isNotEmpty ? r.address : r.id,
    );
  }

  // ---------------------------------------------------------------------------
  // Media Items
  // ---------------------------------------------------------------------------

  @override
  Future<List<MediaItem>> loadMediaItems() async {
    final envelopes = await _loadDocumentsOfType('media_item');
    return _mapActiveDocuments('media_item', envelopes, MediaItem.fromJson);
  }

  @override
  Future<void> saveMediaItems(List<MediaItem> items) async {
    await _saveBrainItems(
      items: items,
      type: 'media_item',
      getId: (m) => m.id,
      getCreatedAt: (m) => m.createdAt,
      getUpdatedAt: (m) => m.updatedAt,
      getTitle: (m) => m.title,
    );
  }

  // ---------------------------------------------------------------------------
  // Games
  // ---------------------------------------------------------------------------

  @override
  Future<List<GameItem>> loadGameItems() async {
    final envelopes = await _loadDocumentsOfType('game_item');
    return _mapActiveDocuments('game_item', envelopes, GameItem.fromJson);
  }

  @override
  Future<void> saveGameItems(List<GameItem> items) async {
    await _saveBrainItems(
      items: items,
      type: 'game_item',
      getId: (g) => g.id,
      getCreatedAt: (g) => g.createdAt,
      getUpdatedAt: (g) => g.updatedAt,
      getTitle: (g) => g.title,
    );
  }

  // ---------------------------------------------------------------------------
  // Books
  // ---------------------------------------------------------------------------

  @override
  Future<List<Book>> loadBooks() async {
    final envelopes = await _loadDocumentsOfType('book');
    return _mapActiveDocuments('book', envelopes, Book.fromJson);
  }

  @override
  Future<void> saveBooks(List<Book> items) async {
    await _saveBrainItems(
      items: items,
      type: 'book',
      getId: (b) => b.id,
      getCreatedAt: (b) => b.createdAt,
      getUpdatedAt: (b) => b.updatedAt,
      getTitle: (b) => b.title,
    );
  }

  // ---------------------------------------------------------------------------
  // Medications
  // ---------------------------------------------------------------------------

  @override
  Future<List<Medication>> loadMedications() async {
    final envelopes = await _loadDocumentsOfType('medication');
    return _mapActiveDocuments('medication', envelopes, Medication.fromJson);
  }

  @override
  Future<void> saveMedications(List<Medication> items) async {
    await _saveBrainItems(
      items: items,
      type: 'medication',
      getId: (m) => m.id,
      getCreatedAt: (m) => m.createdAt,
      getUpdatedAt: (m) => m.updatedAt,
      getTitle: (m) => m.name,
    );
  }

  // ---------------------------------------------------------------------------
  // Gym
  // ---------------------------------------------------------------------------

  @override
  Future<List<GymEntry>> loadGymEntries() async {
    final envelopes = await _loadDocumentsOfType('gym_entry');
    return _mapActiveDocuments('gym_entry', envelopes, GymEntry.fromJson);
  }

  @override
  Future<void> saveGymEntries(List<GymEntry> items) async {
    await _saveBrainItems(
      items: items,
      type: 'gym_entry',
      getId: (entry) => entry.id,
      getCreatedAt: (entry) => entry.createdAt,
      getUpdatedAt: (entry) => entry.updatedAt,
      getTitle: (entry) => entry.title,
    );
  }

  // ---------------------------------------------------------------------------
  // Daily Intentions
  // ---------------------------------------------------------------------------

  @override
  Future<Map<String, String>> loadDailyIntentions() async {
    final envelope = await _engine.loadDocument('daily_intentions');
    if (envelope == null) return {};
    return Map<String, String>.from(
      envelope.data.map((k, v) => MapEntry(k, v as String)),
    );
  }

  // ---------------------------------------------------------------------------
  // Daily Reflections
  // ---------------------------------------------------------------------------

  @override
  Future<Map<String, String>> loadDailyReflections() async {
    final envelope = await _engine.loadDocument('daily_reflections');
    if (envelope == null) return {};
    return Map<String, String>.from(
      envelope.data.map((k, v) => MapEntry(k, v as String)),
    );
  }

  // ---------------------------------------------------------------------------
  // Daily Plans
  // ---------------------------------------------------------------------------

  @override
  Future<Map<String, List<String>>> loadDailyPlans() async {
    final envelope = await _engine.loadDocument('daily_plans');
    if (envelope == null) return {};
    return envelope.data.map(
      (k, v) => MapEntry(k, List<String>.from(v as List)),
    );
  }

  // ---------------------------------------------------------------------------
  // Daily Time Blocks
  // ---------------------------------------------------------------------------

  @override
  Future<Map<String, String>> loadDailyTimeBlocks() async {
    final envelope = await _engine.loadDocument('daily_time_blocks');
    if (envelope == null) return {};
    return Map<String, String>.from(
      envelope.data.map((k, v) => MapEntry(k, v as String)),
    );
  }

  // ---------------------------------------------------------------------------
  // Daily plans, one encrypted file per day
  // ---------------------------------------------------------------------------

  static final RegExp _dailyPlanKey = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  String _dailyPlanPath(String dateKey) =>
      '${StorageConfig.metadataDir}/daily_plans/$dateKey.json';

  void _validateDailyPlanKey(String dateKey) {
    if (!_dailyPlanKey.hasMatch(dateKey)) {
      throw ArgumentError.value(dateKey, 'dateKey', 'Invalid daily plan key.');
    }
  }

  @override
  Future<Map<String, dynamic>?> loadDailyPlan(String dateKey) async {
    _validateDailyPlanKey(dateKey);
    final raw = await _engine.readString(_dailyPlanPath(dateKey));
    if (raw != null) {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw const StorageRecoveryRequiredException(
          'A stored daily plan is not a JSON object.',
        );
      }
      return Map<String, dynamic>.from(decoded);
    }

    // Backward compatibility with the four monolithic planner documents. A
    // day is migrated on first access, so they are never written again. The
    // maps are read once per session: without the cache every day without a
    // file paid four decrypts just to discover it had no legacy data.
    final intentions = _legacyIntentions ??= await loadDailyIntentions();
    final reflections = _legacyReflections ??= await loadDailyReflections();
    final plans = _legacyPlans ??= await loadDailyPlans();
    final blocks = _legacyTimeBlocks ??= await loadDailyTimeBlocks();
    final hasData =
        intentions.containsKey(dateKey) ||
        reflections.containsKey(dateKey) ||
        plans.containsKey(dateKey) ||
        blocks.containsKey(dateKey);
    if (!hasData) return null;

    var timeBlocks = const <dynamic>[];
    final rawBlocks = blocks[dateKey];
    if (rawBlocks != null && rawBlocks.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawBlocks);
        if (decoded is List) timeBlocks = decoded;
      } on FormatException catch (error, stack) {
        AppLogger().warning(
          'Stored daily time blocks could not be read',
          category: LogCategory.storage,
          error: error,
          stack: stack,
        );
      }
    }
    final plan = <String, dynamic>{
      'intention': intentions[dateKey] ?? '',
      'reflection': reflections[dateKey] ?? '',
      'plannedTaskIds': (plans[dateKey] ?? const <String>[]).toList(),
      'timeBlocks': timeBlocks,
    };
    try {
      await saveDailyPlan(dateKey, plan);
    } catch (error, stack) {
      // Migration is an optimization; the old documents remain the source of
      // truth and the day must still open.
      AppLogger().warning(
        'Could not migrate a daily plan to its own file',
        category: LogCategory.storage,
        error: error,
        stack: stack,
      );
    }
    return plan;
  }

  @override
  Future<void> saveDailyPlan(String dateKey, Map<String, dynamic> plan) async {
    _validateDailyPlanKey(dateKey);
    await _engine.writeString(_dailyPlanPath(dateKey), jsonEncode(plan));
    _invalidateStorageSizeCache();
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  Future<List<T>> _loadTrashModels<T>(
    String type,
    T Function(Map<String, dynamic>) fromJson,
  ) async {
    final cached = _trashModels[type];
    if (cached != null) return List<T>.from(cached.cast<T>());
    final items = _mapDocuments(type, await _loadTrashOfType(type), fromJson);
    _trashModels[type] = List<Object>.from(items);
    return items;
  }

  /// Reads only the trash documents of [type]. The first call builds the
  /// session index once; later deletes no longer decrypt every unrelated note,
  /// diary entry or transaction in the trash.
  Future<List<DocumentEnvelope>> _loadTrashOfType(String type) async {
    if (_trashIndex == null) {
      final all = await _engine.loadAllTrash(onUnreadable: _noteUnreadable);
      _trashIndex = {
        for (final document in all)
          document.id: (type: document.type, updatedAt: document.updatedAt),
      };
      return all.where((document) => document.type == type).toList();
    }
    final documents = <DocumentEnvelope>[];
    for (final entry in _trashIndex!.entries) {
      if (entry.value.type != type) continue;
      final document = await _engine.loadFromTrash(entry.key);
      if (document != null && document.type == type) documents.add(document);
    }
    return documents;
  }

  Future<T> _exclusiveTrash<T>(Future<T> Function() action) {
    final result = _trashOperationTail.then((_) => action());
    _trashOperationTail = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<void> _saveTrashItems<T>({
    required List<T> items,
    required String type,
    required String Function(T) getId,
    required DateTime Function(T) getCreatedAt,
    required DateTime Function(T) getUpdatedAt,
    required Map<String, dynamic> Function(T) toJson,
  }) async {
    await _exclusiveTrash(() async {
      if (!_indexLoaded) {
        throw StateError(
          'Trash cannot be changed before storage initialization.',
        );
      }

      final newIds = items.map(getId).toSet();
      if (newIds.length != items.length) {
        throw ArgumentError('Trash items must have unique document ids.');
      }
      final snapshot = List<T>.of(items);

      final stored = _trashIndex ??= {
        for (final document in await _engine.loadAllTrash(
          onUnreadable: _noteUnreadable,
        ))
          document.id: (type: document.type, updatedAt: document.updatedAt),
      };
      // Write every changed item to the trash namespace first. Writing through
      // the active namespace (the old behavior) let a concurrent full-list save
      // recreate a document after it had been moved, so it reappeared on restart.
      for (final item in snapshot) {
        final id = getId(item);
        final updatedAt = getUpdatedAt(item);
        final alreadyStored = stored[id];
        final wasActive =
            _index.get(id) != null || _unreadableDocumentIds.contains(id);
        _index.remove(id);
        _unreadableDocumentIds.remove(id);
        if (alreadyStored == null ||
            alreadyStored.type != type ||
            alreadyStored.updatedAt != updatedAt) {
          final envelope = DocumentEnvelope(
            id: id,
            type: type,
            createdAt: getCreatedAt(item),
            updatedAt: updatedAt,
            data: toJson(item),
          );
          await _engine.saveTrashDocument(envelope);
          stored[id] = (type: type, updatedAt: updatedAt);
        }
        // Only a document that was still active has an active file to remove.
        // Statting every trashed id made one delete cost a filesystem call per
        // item already in the trash.
        if (wasActive) await _engine.deleteDocument(id);
      }

      final merged = <String, Object>{
        for (final item in _trashModels[type] ?? const <Object>[])
          (item as dynamic).id as String: item,
      };
      for (final item in snapshot) {
        merged[getId(item)] = item as Object;
      }
      _trashModels[type] = merged.values.toList();
      _invalidateStorageSizeCache();
      // Trash removal is explicit: deleteTrashDocument, restoreDocumentFromTrash
      // and emptyTrash. Do not infer removals from this caller's snapshot: two
      // concurrent moves would otherwise delete each other's records.
      await _index.save();
      AppLogger().info(
        'Saved ${snapshot.length} $type item(s) in trash',
        category: LogCategory.storage,
        zone: LogZone.trash,
      );
    });
    await _notifyTrashChanged();
  }

  Future<void> _notifyTrashChanged() async {
    final listener = onTrashChanged;
    if (listener == null) return;
    try {
      await listener();
    } catch (error, stack) {
      AppLogger().error(
        'Trash view refresh failed after a storage change',
        category: LogCategory.storage,
        error: error,
        stack: stack,
      );
    }
  }

  Future<void> _saveBrainItems<T>({
    required List<T> items,
    required String type,
    required String Function(T) getId,
    required DateTime Function(T) getCreatedAt,
    required DateTime Function(T) getUpdatedAt,
    required String Function(T) getTitle,
    bool deleteMissing = true,
  }) async {
    // Providers pass their live list; an edit during an awaited write would
    // otherwise throw ConcurrentModificationError halfway through the batch.
    final snapshot = List<T>.of(items);
    final missingIds = <String>{};
    if (deleteMissing) {
      final existingIds = _index.getIdsByType(type).toSet();
      final newIds = snapshot.map(getId).toSet();
      // Documents that could not be read during this session are not part of
      // `items`, but deleting them would throw away data that is still on disk
      // and might be recoverable (a bad payload, a transient read error).
      existingIds.removeAll(_unreadableDocumentIds);
      missingIds.addAll(existingIds.difference(newIds));
    }

    // Write the new/updated documents first. Deleting the removed ids before
    // the writes left no recovery path when a write failed or the process
    // died halfway: those records have no trash copy. Writing first means a
    // failure leaves the old documents in place instead of losing edits.
    for (final item in snapshot) {
      final id = getId(item);
      if (identical(_persistedItems[id], item)) continue;
      final envelope = DocumentEnvelope(
        id: id,
        type: type,
        createdAt: getCreatedAt(item),
        updatedAt: getUpdatedAt(item),
        data: (item as dynamic).toJson() as Map<String, dynamic>,
      );
      await _engine.saveDocument(envelope);
      _index.upsert(
        IndexEntry(
          id: id,
          type: type,
          title: getTitle(item),
          createdAt: getCreatedAt(item),
          updatedAt: getUpdatedAt(item),
        ),
      );
      _persistedItems[id] = item;
    }

    for (final id in missingIds) {
      await _engine.deleteDocument(id);
      _index.remove(id);
      _persistedItems.remove(id);
    }

    _invalidateStorageSizeCache();
    _index.scheduleSave();
    AppLogger().info(
      'Saved ${snapshot.length} $type items',
      category: LogCategory.storage,
    );
  }
}

class _ProjectBundleJournal {
  const _ProjectBundleJournal({required this.state, required this.documentIds});

  final String state;
  final List<String> documentIds;
}
