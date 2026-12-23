// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:second_brain/l10n/app_localizations.dart';

import '../../config/design/app_colors.dart';
import '../../core/global_exception_manager.dart';
import '../../providers/books_provider.dart';
import '../../providers/daily_planner_provider.dart';
import '../../providers/diary_provider.dart';
import '../../providers/event_type_configs_provider.dart';
import '../../providers/events_provider.dart';
import '../../providers/finance_provider.dart';
import '../../providers/goals_provider.dart';
import '../../providers/gym_provider.dart';
import '../../providers/media_provider.dart';
import '../../providers/game_provider.dart';
import '../../providers/medications_provider.dart';
import '../../providers/parking_provider.dart';
import '../../providers/notes_provider.dart';
import '../../providers/projects_provider.dart';
import '../../providers/search_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tags_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../providers/trash_provider.dart';
import '../../providers/trips_provider.dart';
import '../../services/lock_service.dart';
import '../../services/media/image_cache_manager.dart';
import '../../services/notification_service.dart';
import '../../services/readable_export_service.dart';
import '../../services/security/backup_passphrase_policy.dart';
import '../../services/interfaces/storage_service_interface.dart';
import '../../services/storage/backup/backup_manager.dart';
import '../../services/storage/file_storage_service.dart';
import '../../services/storage/engine/storage_engine.dart';
import '../../services/storage/storage_config.dart';
import '../../utils/byte_format.dart';
import '../../utils/format_prefs.dart';
import '../../utils/notification_service_v2.dart';
import '../../providers/provider_flush.dart';
import '../../utils/share_outcome.dart';
import '../../utils/temporary_file_cleanup.dart';
import '../../widgets/app_text_form_field.dart';
import '../../widgets/backup_restore_picker.dart';
import '../../widgets/countdown_delete_dialog.dart';
import '../../widgets/dispose_on_unmount.dart';
import '../../widgets/fixed_messages.dart';

class DataScreen extends StatefulWidget {
  final bool startRestoreOnOpen;

  const DataScreen({super.key, this.startRestoreOnOpen = false});

  @override
  State<DataScreen> createState() => _DataScreenState();
}

class _DataScreenState extends State<DataScreen> {
  _DataTask? _dataTask;
  bool get _isBusy => _dataTask != null;
  bool _unreadableDismissed = false;
  bool _storageInfoRequested = false;
  bool _storageSizeFailed = false;
  String _storageSize = '';
  List<_StorageSection> _sections = [];
  int _unreadableDocuments = 0;
  List<InternalBackup> _internalBackups = const [];
  bool _backupsLoaded = false;
  bool _backupsFailed = false;
  bool _automaticBackupFailed = false;

  @override
  void initState() {
    super.initState();
    if (widget.startRestoreOnOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_restore());
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_storageInfoRequested) return;
    _storageInfoRequested = true;
    unawaited(_loadStorageInfo());
  }

  Future<void> _loadStorageInfo() async {
    final l10n = AppLocalizations.of(context);
    final storage = context.read<IStorageService>() as FileStorageService;
    final engine = storage.engine;
    // Failures here must not hide the automatic-backup card: it is the one
    // place that tells the user whether a recent copy actually exists.
    await _loadBackupInfo(
      storage.backupManager,
      automaticFailed: storage.lastAutomaticBackupError != null,
    );
    // Documents that failed to deserialize are skipped on load so the rest of
    // the data stays usable. They are tracked internally; surfacing the count
    // here turns a silent gap into something the user can act on.
    final unreadable = storage.unreadableDocumentIds.length;

    try {
      final sections = await Future.wait([
        _section(
          engine,
          StorageConfig.documentsDir,
          l10n.storageDocuments,
          Icons.description,
        ),
        _section(
          engine,
          StorageConfig.attachmentsDir,
          l10n.attachments,
          Icons.attach_file,
        ),
        _section(
          engine,
          StorageConfig.metadataDir,
          l10n.storageMetadata,
          Icons.settings,
        ),
        _section(
          engine,
          StorageConfig.backupsDir,
          l10n.storageBackups,
          Icons.backup,
        ),
        _section(
          engine,
          StorageConfig.trashDir,
          l10n.trash,
          Icons.delete_outline,
        ),
        _section(
          engine,
          StorageConfig.tempDir,
          l10n.storageTemporary,
          Icons.timer_outlined,
        ),
      ]);

      if (!mounted) return;
      final total = sections.fold<int>(0, (sum, s) => sum + s.bytes);
      setState(() {
        _sections = sections;
        _storageSize = formatBytes(total);
        _storageSizeFailed = false;
        _unreadableDocuments = unreadable;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _storageSizeFailed = true);
    }
  }

  Future<void> _loadBackupInfo(
    BackupManager backupManager, {
    required bool automaticFailed,
  }) async {
    try {
      final backups = await backupManager.listInternalBackups();
      if (!mounted) return;
      setState(() {
        _internalBackups = backups;
        _backupsLoaded = true;
        _backupsFailed = false;
        _automaticBackupFailed = automaticFailed;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _backupsLoaded = true;
        _backupsFailed = true;
        _automaticBackupFailed = automaticFailed;
      });
    }
  }

  Future<_StorageSection> _section(
    StorageEngine engine,
    String path,
    String label,
    IconData icon,
  ) async {
    final bytes = await engine.getDirectorySize(path);
    return _StorageSection(label, icon, bytes, path);
  }

  String _sizeLabel(AppLocalizations l10n) {
    if (_storageSizeFailed) return l10n.unknown;
    if (_storageSize.isEmpty) return l10n.calculating;
    return _storageSize;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lastPortableBackupAt = context
        .watch<SettingsProvider>()
        .lastPortableBackupAt
        ?.toLocal();
    final content = Scaffold(
      appBar: AppBar(
        title: Text(l10n.dataManagement),
        bottom: _isBusy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(3),
                child: LinearProgressIndicator(minHeight: 3),
              )
            : null,
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadStorageInfo,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              FixedMessageStack(
                padding: EdgeInsets.zero,
                messages: [
                  if (_unreadableDocuments > 0 && !_unreadableDismissed)
                    FixedMessage(
                      type: NotificationType.warning,
                      title: l10n.unreadableDocumentsTitle,
                      message: l10n.unreadableDocumentsMessage(
                        _unreadableDocuments,
                      ),
                      footer: Padding(
                        padding: const EdgeInsets.fromLTRB(0, 0, 0, 12),
                        child: Row(
                          children: [
                            Icon(
                              Icons.route_outlined,
                              size: 14,
                              color: BrainColors.of(context).textTertiary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                l10n.unreadableDocumentsHint,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: BrainColors.of(context).textTertiary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      onClose: () => setState(
                        () => _unreadableDismissed = true,
                      ),
                    ),
                ],
              ),
              _SectionHeader(
                      icon: Icons.storage_rounded,
                      title: l10n.storageTitle,
                    ),
                    _StorageInfoCard(
                      storageSize: _sizeLabel(l10n),
                      onTap: _showStorageBreakdown,
                    ),
                    _SectionHeader(
                      icon: Icons.backup_outlined,
                      title: l10n.backupSectionTitle,
                    ),
                    BackupStatusCard(
                      backups: _internalBackups,
                      loaded: _backupsLoaded,
                      failed: _backupsFailed,
                      automaticFailed: _automaticBackupFailed,
                      lastPortableBackupAt: lastPortableBackupAt,
                    ),
                    const SizedBox(height: 12),
                    _ActionCard(
                      icon: Icons.file_download_outlined,
                      title: l10n.exportData,
                      subtitle: l10n.exportSubtitle,
                      buttonLabel: l10n.exportData,
                      isBusy: _dataTask == _DataTask.export,
                      enabled: !_isBusy,
                      onPressed: _export,
                    ),
                    const SizedBox(height: 12),
                    _ActionCard(
                      icon: Icons.description_outlined,
                      title: l10n.exportReadableData,
                      subtitle: l10n.exportReadableSubtitle,
                      buttonLabel: l10n.exportReadableData,
                      isBusy: _dataTask == _DataTask.readableExport,
                      enabled: !_isBusy,
                      onPressed: _exportReadable,
                    ),
                    const SizedBox(height: 12),
                    _ActionCard(
                      icon: Icons.restore_outlined,
                      title: l10n.importData,
                      subtitle: l10n.importSubtitle,
                      buttonLabel: l10n.restore,
                      isBusy: _dataTask == _DataTask.restore,
                      enabled: !_isBusy,
                      onPressed: _restore,
                    ),
                    _SectionHeader(
                      icon: Icons.warning_amber_rounded,
                      title: l10n.dangerZoneTitle,
                    ),
                    _ActionCard(
                      icon: Icons.delete_forever_outlined,
                      title: l10n.clearAllData,
                      subtitle: l10n.deleteAllDataSubtitle,
                      buttonLabel: l10n.clearAllData,
                      isBusy: _dataTask == _DataTask.deleteAll,
                      enabled: !_isBusy,
              isDestructive: true,
              onPressed: _deleteAll,
            ),
          ],
          ),
        ),
      ),
    );
    return PopScope(canPop: !_isBusy, child: content);
  }

  void _showStorageBreakdown() {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final total = _sections.fold<int>(0, (sum, s) => sum + s.bytes);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.textTertiary.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.storageDistribution,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  formatBytes(total),
                  style: TextStyle(fontSize: 13, color: colors.textSecondary),
                ),
                const SizedBox(height: 16),
                ..._sections.map(
                  (s) => _BreakdownRow(
                    section: s,
                    total: total,
                    formatSize: formatBytes,
                    // Attachments are referenced by notes and diary entries;
                    // deleting the folder here would leave those records with
                    // dead paths. Documents are every user record: deleting
                    // that directory here would bypass the trash and there is
                    // no draft copy to undo it. Free either through the
                    // records or through a backup restore, never this list.
                    onManage:
                        s.bytes > 0 &&
                            s.path != StorageConfig.attachmentsDir &&
                            s.path != StorageConfig.documentsDir
                        ? () => _manageSection(ctx, s)
                        : null,
                  ),
                ),
                if (_sections.every((s) => s.bytes == 0))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      l10n.noStoredData,
                      style: TextStyle(color: colors.textSecondary),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _manageSection(BuildContext ctx, _StorageSection section) async {
    final l10n = AppLocalizations.of(context);
    if (section.path == StorageConfig.metadataDir) {
      showWarningDialog(l10n.cannotDeleteMetadata);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: ctx,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: BrainColors.of(dialogCtx).card,
        title: Text(l10n.deleteDataTitle),
        content: Text(
          l10n.deleteSectionConfirm(section.name, formatBytes(section.bytes)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style: FilledButton.styleFrom(
              backgroundColor: BrainColors.of(
                context,
              ).red.withValues(alpha: 0.8),
            ),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!ctx.mounted) return;

    await _clearSubDir(section.path, ctx);
  }

  /// Runs after a restore attempt whose outcome is unknown. The store may be
  /// untouched or already replaced; reading it again is safe in both cases and
  /// keeps the in-memory providers from overwriting a committed restore.
  Future<void> _reloadAfterPossibleRestore() async {
    try {
      await context.read<SettingsProvider>().load();
    } catch (error, stack) {
      GlobalExceptionManager.instance.record(
        error,
        stack,
        source: GlobalErrorSource.handledOperation,
        showBanner: false,
      );
    }
    if (!mounted) return;
    final storage = context.read<IStorageService>();
    if (storage is FileStorageService) {
      try {
        await storage.reloadIndex();
      } catch (error, stack) {
        GlobalExceptionManager.instance.record(
          error,
          stack,
          source: GlobalErrorSource.handledOperation,
          showBanner: false,
        );
      }
    }
    await _reloadAfterRestore();
  }

  /// Reloads every provider from storage after a restore or clear. Failures are
  /// logged per provider so one broken document cannot abort the whole refresh,
  /// but the caller must not report success when any collection stayed unread.
  Future<bool> _reloadAfterRestore() async {
    final trash = context.read<TrashProvider>();
    final search = context.read<SearchProvider>();
    final loaders = <String, Future<void> Function()>{
      'tasks': () => context.read<TasksProvider>().loadTasks(force: true),
      'projects': () =>
          context.read<ProjectsProvider>().loadProjects(force: true),
      'notes': () => context.read<NotesProvider>().loadNotes(force: true),
      'goals': () => context.read<GoalsProvider>().loadGoals(force: true),
      'tags': () => context.read<TagsProvider>().loadTags(force: true),
      'events': () => context.read<EventsProvider>().loadEvents(force: true),
      'diary': () => context.read<DiaryProvider>().loadEntries(force: true),
      'finance': () =>
          context.read<FinanceProvider>().loadTransactions(force: true),
      'trips': () => context.read<TripsProvider>().loadTrips(force: true),
      'parking': () => context.read<ParkingProvider>().loadRecords(force: true),
      'media': () => context.read<MediaProvider>().loadItems(force: true),
      'games': () => context.read<GameProvider>().loadItems(force: true),
      'books': () => context.read<BooksProvider>().loadItems(force: true),
      'medications': () =>
          context.read<MedicationsProvider>().loadItems(force: true),
      'gym': () => context.read<GymProvider>().loadEntries(force: true),
      'eventTypeConfigs': () =>
          context.read<EventTypeConfigsProvider>().loadConfigs(force: true),
      'dailyPlanner': context.read<DailyPlannerProvider>().load,
    };
    for (final entry in loaders.entries) {
      try {
        await entry.value();
      } catch (error, stack) {
        GlobalExceptionManager.instance.record(
          error,
          stack,
          source: GlobalErrorSource.handledOperation,
          showBanner: false,
        );
      }
    }
    try {
      await trash.reload();
    } catch (error, stack) {
      GlobalExceptionManager.instance.record(
        error,
        stack,
        source: GlobalErrorSource.handledOperation,
        showBanner: false,
      );
    }
    if (!mounted) return false;
    final reloadFailed =
        trash.loadFailed ||
        context.read<TasksProvider>().loadFailed ||
        context.read<ProjectsProvider>().loadFailed ||
        context.read<NotesProvider>().loadFailed ||
        context.read<GoalsProvider>().loadFailed ||
        context.read<TagsProvider>().loadFailed ||
        context.read<EventsProvider>().loadFailed ||
        context.read<DiaryProvider>().loadFailed ||
        context.read<FinanceProvider>().loadFailed ||
        context.read<TripsProvider>().loadFailed ||
        context.read<ParkingProvider>().loadFailed ||
        context.read<MediaProvider>().loadFailed ||
        context.read<GameProvider>().loadFailed ||
        context.read<BooksProvider>().loadFailed ||
        context.read<MedicationsProvider>().loadFailed ||
        context.read<GymProvider>().loadFailed ||
        context.read<EventTypeConfigsProvider>().loadFailed ||
        context.read<DailyPlannerProvider>().loadFailed;
    if (mounted) {
      search.clear();
      await SgiImageCache.clearAll();
      if (!mounted) return false;
      // A restore can replace the PIN/biometric configuration. Never leave the
      // restored data readable in the current session just because it was
      // unlocked before the restore.
      final restoredSettings = context.read<SettingsProvider>();
      if (restoredSettings.pinLockEnabled ||
          restoredSettings.biometricLockEnabled) {
        context.read<LockService>().lock();
      }
    }
    await _rescheduleNotifications();
    return !reloadFailed;
  }

  /// The restored documents replace the ones the scheduled notifications were
  /// built from, so the reminders have to be planned again from the new data.
  Future<void> _rescheduleNotifications() async {
    final tasksProvider = context.read<TasksProvider>();
    final events = context.read<EventsProvider>();
    // rescheduleAll starts with cancelAll(). If either collection failed to
    // reload, its list is empty and rescheduling would delete valid reminders.
    if (!tasksProvider.isLoaded || !events.isLoaded) return;
    try {
      final tasks = tasksProvider.tasks;
      await NotificationService.rescheduleAll(tasks);
      await NotificationService.scheduleDailySummary(tasks);
      await events.rescheduleAllEventReminders();
      await NotificationService.schedulePortableBackupReminder(
        lastExportedAt: context.read<SettingsProvider>().lastPortableBackupAt,
      );
    } catch (error, stack) {
      GlobalExceptionManager.instance.record(
        error,
        stack,
        source: GlobalErrorSource.handledOperation,
        showBanner: false,
      );
    }
  }

  Future<void> _clearSubDir(String subpath, BuildContext ctx) async {
    final l10n = AppLocalizations.of(context);
    final trash = context.read<TrashProvider>();
    final storage = context.read<IStorageService>() as FileStorageService;
    try {
      await flushAllProviders(context);
    } catch (error, stack) {
      GlobalExceptionManager.instance.record(
        error,
        stack,
        source: GlobalErrorSource.handledOperation,
        showBanner: false,
      );
      if (mounted) showErrorDialog(l10n.deleteDataFailed);
      return;
    }
    if (!mounted) return;
    if (subpath == StorageConfig.trashDir) {
      // Use the trash controller so attachments referenced only by the deleted
      // notes/entries are removed too; deleting the directory directly left
      // those bytes orphaned forever.
      await trash.emptyAll();
      if (ctx.mounted) Navigator.pop(ctx);
      await _loadStorageInfo();
      return;
    }
    try {
      await storage.engine.clearDirectory(subpath);

      if (subpath == StorageConfig.documentsDir) {
        await storage.index.clear();
        await storage.reloadIndex();
        await storage.pruneUnreferencedAttachments();
        await _reloadAfterRestore();
      }

      if (ctx.mounted) Navigator.pop(ctx);
      await _loadStorageInfo();
      if (!mounted) return;
      showSuccessNotification(
        l10n.storageSectionDeleted(sectionName(l10n, subpath)),
      );
    } catch (error, stack) {
      GlobalExceptionManager.instance.record(
        error,
        stack,
        source: GlobalErrorSource.handledOperation,
        showBanner: false,
      );
      if (!mounted) return;
      showErrorDialog(l10n.deleteDataFailed);
    }
  }

  String sectionName(AppLocalizations l10n, String path) {
    switch (path) {
      case StorageConfig.documentsDir:
        return l10n.storageDocuments;
      case StorageConfig.attachmentsDir:
        return l10n.attachments;
      case StorageConfig.metadataDir:
        return l10n.storageMetadata;
      case StorageConfig.backupsDir:
        return l10n.storageBackups;
      case StorageConfig.trashDir:
        return l10n.trash;
      case StorageConfig.tempDir:
        return l10n.storageTemporary;
      default:
        return l10n.storageFiles;
    }
  }

  Future<String?> _showBackupPassphraseDialog({required bool confirm}) {
    final passphraseController = TextEditingController();
    final confirmationController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    return showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final l10n = AppLocalizations.of(dialogContext);
        return DisposeOnUnmount(
          onDispose: () {
            passphraseController.dispose();
            confirmationController.dispose();
          },
          child: AlertDialog(
            backgroundColor: BrainColors.of(dialogContext).card,
            title: Text(l10n.backupPassphraseTitle),
            content: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      confirm
                          ? l10n.backupPassphraseHelp
                          : l10n.backupPassphraseRestoreHelp,
                    ),
                    const SizedBox(height: 16),
                    AppTextFormField(
                      controller: passphraseController,
                      obscureText: true,
                      autofocus: true,
                      autofillHints: [
                        confirm
                            ? AutofillHints.newPassword
                            : AutofillHints.password,
                      ],
                      decoration: InputDecoration(
                        labelText: l10n.backupPassphraseField,
                      ),
                      validator: (value) {
                        if (confirm &&
                            !BackupPassphrasePolicy.meetsMinimum(value ?? '')) {
                          return l10n.backupPassphraseTooShort;
                        }
                        if (!confirm &&
                            !BackupPassphrasePolicy.isProvidedForRestore(
                              value,
                            )) {
                          return l10n.backupPassphraseRequired;
                        }
                        if (confirm && value != confirmationController.text) {
                          return l10n.backupPassphraseMismatch;
                        }
                        return null;
                      },
                    ),
                    if (confirm) ...[
                      const SizedBox(height: 12),
                      AppTextFormField(
                        controller: confirmationController,
                        obscureText: true,
                        autofillHints: const [AutofillHints.newPassword],
                        decoration: InputDecoration(
                          labelText: l10n.backupPassphraseConfirmField,
                        ),
                        validator: (value) => value == passphraseController.text
                            ? null
                            : l10n.backupPassphraseMismatch,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () {
                  if (formKey.currentState?.validate() ?? false) {
                    Navigator.pop(dialogContext, passphraseController.text);
                  }
                },
                child: Text(l10n.continueLabel),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _export() async {
    final l10n = AppLocalizations.of(context);
    final passphrase = await _showBackupPassphraseDialog(confirm: true);
    if (passphrase == null || !mounted) return;

    setState(() => _dataTask = _DataTask.export);
    try {
      final storage = context.read<IStorageService>() as FileStorageService;
      await flushAllProviders(context);
      if (!mounted) return;
      final backupManager = storage.backupManager;
      final filePath = await backupManager.createExportableBackup(
        passphrase: passphrase,
      );
      scheduleTemporaryFileDeletion(File(filePath));
      if (!mounted) return;
      final result = await SharePlus.instance.share(
        ShareParams(
          files: [XFile(filePath)],
          subject: l10n.backupPassphraseTitle,
        ),
      );
      if (!mounted) return;
      final outcome = shareOutcomeFrom(result);
      if (outcome == ShareOutcome.cancelled) return;
      if (outcome == ShareOutcome.failed) {
        showErrorDialog(l10n.exportFailed);
        return;
      }
      final settings = context.read<SettingsProvider>();
      await settings.markPortableBackupExported();
      await NotificationService.schedulePortableBackupReminder(
        lastExportedAt: settings.lastPortableBackupAt,
      );
      if (!mounted) return;
      showSuccessNotification(l10n.backupCreated);
    } catch (error, stack) {
      GlobalExceptionManager.instance.record(
        error,
        stack,
        source: GlobalErrorSource.handledOperation,
        showBanner: false,
      );
      if (!mounted) return;
      showErrorDialog(l10n.exportFailed);
    } finally {
      if (mounted) setState(() => _dataTask = null);
    }
  }

  Future<void> _exportReadable() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: BrainColors.of(dialogContext).card,
        title: Text(l10n.exportReadableConfirmTitle),
        content: Text(l10n.exportReadableConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppLocalizations.of(dialogContext).cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.continueLabel),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _dataTask = _DataTask.readableExport);
    try {
      final storage = context.read<IStorageService>() as FileStorageService;
      await flushAllProviders(context);
      if (!mounted) return;
      final result = await ReadableExportService.createArchive(storage.engine);
      scheduleTemporaryPlaintextDeletion(result.file);
      if (!mounted) return;
      final shareResult = await SharePlus.instance.share(
        ShareParams(
          files: [XFile(result.file.path)],
          subject: l10n.exportReadableData,
        ),
      );
      if (!mounted) return;
      final outcome = shareOutcomeFrom(shareResult);
      if (outcome == ShareOutcome.cancelled) return;
      if (outcome == ShareOutcome.failed) {
        showErrorDialog(l10n.exportFailed);
        return;
      }
      showSuccessNotification(l10n.exportReadableCreated);
    } catch (error, stack) {
      GlobalExceptionManager.instance.record(
        error,
        stack,
        source: GlobalErrorSource.handledOperation,
        showBanner: false,
      );
      if (!mounted) return;
      showErrorDialog(l10n.exportFailed);
    } finally {
      if (mounted) setState(() => _dataTask = null);
    }
  }

  Future<bool> _restoreSelectedInternalBackup(
    BackupManager backupManager,
    String path,
  ) async {
    await backupManager.restoreFromZip(path);
    return true;
  }

  Future<void> _restore() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: BrainColors.of(dialogContext).card,
        title: Text(AppLocalizations.of(dialogContext).restore),
        content: Text(l10n.restoreReplaceWarning),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppLocalizations.of(dialogContext).cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.continueLabel),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _dataTask = _DataTask.restore);
    try {
      final storage = context.read<IStorageService>() as FileStorageService;
      final backupManager = storage.backupManager;
      // No provider may write its pre-restore snapshot after the store has
      // been replaced.
      await flushAllProviders(context);
      if (!mounted) return;
      // A successful restore of the wrong file cannot be undone. Snapshot the
      // current store before listing backups, so retention cannot delete the
      // backup the user picks.
      await backupManager.createInternalBackup(force: true);
      if (!mounted) return;
      final internalBackups = await backupManager.listInternalBackups();
      if (!mounted) return;
      final selection = await showBackupRestorePicker(
        context,
        internalBackups: internalBackups,
        loadPreview: backupManager.previewBackup,
      );
      if (selection == null || !mounted) return;
      final restored = selection.isExternal
          ? await backupManager.restoreFromFile(
              requestPassphrase: () =>
                  _showBackupPassphraseDialog(confirm: false),
              confirmRestore: (path, preview) async {
                final sizeBytes = await File(path).length();
                if (!mounted) return false;
                return showBackupFileRestoreConfirmation(
                  context,
                  fileName: p.basename(path),
                  sizeBytes: sizeBytes,
                  preview: preview,
                );
              },
              // The picker and passphrase dialog can span a resume, which
              // may schedule a provider save. Flush immediately before the
              // directories are replaced.
              beforeRestore: () async {
                if (mounted) await flushAllProviders(context);
              },
            )
          : await () async {
              if (!mounted) return false;
              await flushAllProviders(context);
              if (!mounted) return false;
              return _restoreSelectedInternalBackup(
                backupManager,
                selection.path!,
              );
            }();
      if (!restored) return;
      if (!mounted) return;

      // The restore replaces storage and secure PIN metadata on disk, so the
      // in-memory settings, index and provider lists are stale until reloaded.
      // A bad settings payload must not skip the provider reload: the data is
      // already replaced and saving stale lists would overwrite the restore.
      try {
        await context.read<SettingsProvider>().load();
      } catch (error, stack) {
        GlobalExceptionManager.instance.record(
          error,
          stack,
          source: GlobalErrorSource.handledOperation,
          showBanner: false,
        );
      }
      await storage.reloadIndex();
      final reloaded = await _reloadAfterRestore();
      if (!reloaded) {
        if (mounted) showErrorDialog(l10n.restoreFailed);
        return;
      }
      await _loadStorageInfo();

      if (!mounted) return;
      showSuccessNotification(l10n.dataRestored);
      if (widget.startRestoreOnOpen && mounted) {
        Navigator.of(context).pop();
      }
    } catch (error, stack) {
      GlobalExceptionManager.instance.record(
        error,
        stack,
        source: GlobalErrorSource.handledOperation,
        showBanner: false,
      );
      if (!mounted) return;
      // The failure can happen after the directories were already swapped
      // (only cleanup or the journal failed). Reloading here is harmless when
      // the old store is intact and prevents this session from saving its
      // pre-restore lists over a store that is already the restored one.
      await _reloadAfterPossibleRestore();
      if (!mounted) return;
      showErrorDialog(l10n.restoreFailed);
    } finally {
      if (mounted) setState(() => _dataTask = null);
    }
  }

  Future<void> _deleteAll() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => CountdownDeleteDialog(
        title: AppLocalizations.of(dialogContext).clearAllData,
        message: l10n.deleteAllWarning,
        confirmLabel: AppLocalizations.of(dialogContext).permanentlyDelete,
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _dataTask = _DataTask.deleteAll);
    try {
      final storage = context.read<IStorageService>() as FileStorageService;
      final settings = context.read<SettingsProvider>();
      await flushAllProviders(context);
      if (!mounted) return;
      // Clear the data first. If this fails, the user keeps their settings and
      // can retry; resetting first would lose them while the data remains.
      await storage.clearAll();
      await settings.resetToDefaults();
      await NotificationService.cancelAll();
      await storage.reloadIndex();
      final reloaded = await _reloadAfterRestore();
      if (!reloaded) {
        if (mounted) showErrorDialog(l10n.deleteDataFailed);
        return;
      }

      await _loadStorageInfo();

      if (!mounted) return;
      showSuccessNotification(l10n.allDataDeleted);
    } catch (error, stack) {
      GlobalExceptionManager.instance.record(
        error,
        stack,
        source: GlobalErrorSource.handledOperation,
        showBanner: false,
      );
      if (!mounted) return;
      showErrorDialog(l10n.deleteDataFailed);
    } finally {
      if (mounted) setState(() => _dataTask = null);
    }
  }
}

class _BreakdownRow extends StatelessWidget {
  final _StorageSection section;
  final int total;
  final String Function(int) formatSize;
  final VoidCallback? onManage;

  const _BreakdownRow({
    required this.section,
    required this.total,
    required this.formatSize,
    this.onManage,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final fraction = total > 0 ? section.bytes / total : 0.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: colors.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(section.icon, size: 18, color: colors.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      section.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      formatSize(section.bytes),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: 6,
                    backgroundColor: colors.textTertiary.withValues(
                      alpha: 0.15,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (onManage != null) ...[
            const SizedBox(width: 8),
            IconButton(
              onPressed: onManage,
              icon: Icon(
                Icons.manage_search_outlined,
                size: 20,
                color: colors.textTertiary,
              ),
              tooltip: l10n.manageSection,
              visualDensity: VisualDensity.compact,
            ),
          ],
        ],
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String buttonLabel;
  final bool isBusy;
  final bool enabled;
  final bool isDestructive;
  final VoidCallback onPressed;

  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.isBusy,
    required this.enabled,
    this.isDestructive = false,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: (isDestructive ? colors.red : colors.accent)
                        .withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    color: isDestructive ? colors.red : colors.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              subtitle,
              style: TextStyle(fontSize: 13, color: colors.textSecondary),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: enabled ? onPressed : null,
                style: isDestructive
                    ? FilledButton.styleFrom(
                        backgroundColor: colors.red.withValues(alpha: 0.8),
                        foregroundColor: BrainColors.readableOn(colors.red),
                      )
                    : null,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isBusy)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      Icon(icon),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(buttonLabel, textAlign: TextAlign.center),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;

  const _SectionHeader({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: colors.textTertiary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: colors.textTertiary,
                letterSpacing: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows the automatic copy the app creates on startup: when it was made, its
/// size and whether it is recent enough to count on. [now] is injectable so a
/// test can pin staleness.
class BackupStatusCard extends StatelessWidget {
  const BackupStatusCard({
    super.key,
    required this.backups,
    required this.loaded,
    required this.failed,
    this.automaticFailed = false,
    this.lastPortableBackupAt,
    this.now,
  });

  final List<InternalBackup> backups;
  final bool loaded;
  final bool failed;
  final bool automaticFailed;
  final DateTime? lastPortableBackupAt;
  final DateTime? now;

  static const Duration staleAfter = Duration(hours: 48);
  static const Duration portableStaleAfter = Duration(days: 30);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final reference = now ?? DateTime.now();
    final latest = backups.isEmpty ? null : backups.first;
    final stale =
        latest != null && reference.difference(latest.modifiedAt) > staleAfter;
    final portable = lastPortableBackupAt;
    final portableStale =
        portable != null &&
        reference.difference(portable) > portableStaleAfter;
    final statusColor = failed || stale || automaticFailed
        ? colors.orange
        : colors.green;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    failed || stale || automaticFailed
                        ? Icons.warning_amber_rounded
                        : Icons.backup_outlined,
                    color: statusColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.backupStatusTitle,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (!loaded)
              Text(
                l10n.calculating,
                style: TextStyle(fontSize: 13, color: colors.textSecondary),
              )
            else if (failed)
              Text(
                l10n.backupStatusFailed,
                style: TextStyle(fontSize: 13, color: colors.textSecondary),
              )
            else if (latest == null)
              Text(
                l10n.backupStatusEmpty,
                style: TextStyle(
                  fontSize: 13,
                  color: colors.textSecondary,
                  height: 1.4,
                ),
              )
            else ...[
              Text(
                l10n.backupStatusLast(
                  FormatPrefs.formatDateTime(latest.modifiedAt),
                  formatBytes(latest.sizeBytes),
                ),
                style: TextStyle(fontSize: 13, color: colors.textSecondary),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.backupStatusCount(
                  backups.length,
                  BackupManager.maxInternalBackups,
                ),
                style: TextStyle(fontSize: 12, color: colors.textTertiary),
              ),
              if (stale) ...[
                const SizedBox(height: 6),
                Text(
                  l10n.backupStatusStale,
                  style: TextStyle(fontSize: 12, color: colors.textPrimary),
                ),
              ],
            ],
            if (automaticFailed) ...[
              const SizedBox(height: 6),
              Text(
                l10n.backupStatusAutomaticFailed,
                style: TextStyle(fontSize: 12, color: colors.textPrimary),
              ),
            ],
            if (loaded) ...[
              const SizedBox(height: 8),
              Text(
                portable == null
                    ? l10n.portableBackupNever
                    : portableStale
                    ? l10n.portableBackupStale(
                        FormatPrefs.formatDateTime(portable),
                      )
                    : l10n.portableBackupLast(
                        FormatPrefs.formatDateTime(portable),
                      ),
                style: TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: portable == null || portableStale
                      ? colors.textPrimary
                      : colors.textTertiary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StorageInfoCard extends StatelessWidget {
  final String storageSize;
  final VoidCallback onTap;

  const _StorageInfoCard({required this.storageSize, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: colors.green.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.storage_rounded, color: colors.green),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.storageTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.storageSubtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textTertiary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: colors.green.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        storageSize,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                color: colors.textTertiary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _DataTask { export, readableExport, restore, deleteAll }

class _StorageSection {
  final String name;
  final IconData icon;
  final int bytes;
  final String path;

  const _StorageSection(this.name, this.icon, this.bytes, this.path);
}
