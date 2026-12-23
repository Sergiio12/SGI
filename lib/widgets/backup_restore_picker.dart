// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../services/storage/backup/backup_manager.dart';
import '../services/storage/storage_config.dart';
import '../utils/byte_format.dart';
import '../utils/format_prefs.dart';
import '../utils/logging.dart';

Future<BackupPreview?> _loadPreview(
  Future<BackupPreview> Function(String path) loadPreview,
  String path,
) async {
  try {
    return await loadPreview(path);
  } catch (error, stack) {
    AppLogger().warning(
      'Could not preview an internal backup',
      category: LogCategory.backup,
      error: error,
      stack: stack,
    );
    return null;
  }
}

class BackupRestoreSelection {
  const BackupRestoreSelection.internal(this.path) : isExternal = false;
  const BackupRestoreSelection.external() : path = null, isExternal = true;

  final String? path;
  final bool isExternal;
}

Future<BackupRestoreSelection?> showBackupRestorePicker(
  BuildContext context, {
  required List<InternalBackup> internalBackups,
  Future<BackupPreview> Function(String path)? loadPreview,
}) {
  return showDialog<BackupRestoreSelection>(
    context: context,
    builder: (dialogContext) {
      final l10n = AppLocalizations.of(dialogContext);
      return AlertDialog(
        title: Text(l10n.restoreEncryptedBackup),
        content: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 480,
            maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.65,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.restoreSameDeviceBackupHelp),
                const SizedBox(height: 12),
                if (internalBackups.isEmpty)
                  Text(l10n.noSameDeviceBackups)
                else
                  ...internalBackups.map((backup) {
                    final date = FormatPrefs.formatDateTime(backup.modifiedAt);
                    final size = formatBytes(backup.sizeBytes);
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.backup_outlined),
                      title: Text(date),
                      subtitle: Text(size),
                      onTap: () async {
                        final Future<BackupPreview?>? previewFuture;
                        if (loadPreview == null) {
                          previewFuture = null;
                        } else {
                          previewFuture = _loadPreview(
                            loadPreview,
                            backup.path,
                          );
                        }
                        final confirmed = await showDialog<bool>(
                          context: dialogContext,
                          builder: (confirmContext) => _RestoreConfirmDialog(
                            date: date,
                            size: size,
                            previewFuture: previewFuture,
                          ),
                        );
                        if (confirmed == true && dialogContext.mounted) {
                          Navigator.of(
                            dialogContext,
                          ).pop(BackupRestoreSelection.internal(backup.path));
                        }
                      },
                    );
                  }),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.cancel),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(
              dialogContext,
            ).pop(const BackupRestoreSelection.external()),
            child: Text(l10n.chooseBackupFile),
          ),
        ],
      );
    },
  );
}

/// Confirms a backup file chosen from the platform picker before restoring it.
///
/// [preview] is null when the archive could not be listed, for example an old
/// plaintext backup. Restoring stays available because restore still validates
/// the archive before replacing anything.
Future<bool> showBackupFileRestoreConfirmation(
  BuildContext context, {
  required String fileName,
  required int sizeBytes,
  BackupPreview? preview,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final l10n = AppLocalizations.of(dialogContext);
      final colors = BrainColors.of(dialogContext);
      return AlertDialog(
        backgroundColor: colors.card,
        title: Text(l10n.restore),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.restoreReplaceWarning),
            const SizedBox(height: 12),
            Text(
              fileName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Text(formatBytes(sizeBytes)),
            const SizedBox(height: 12),
            Text(
              preview == null
                  ? l10n.restoreBackupPreviewUnavailable
                  : l10n.restoreBackupPreview(
                      preview.countFor(StorageConfig.documentsDir),
                      preview.countFor(StorageConfig.attachmentsDir),
                      preview.countFor(StorageConfig.metadataDir),
                      preview.countFor(StorageConfig.trashDir),
                    ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.continueLabel),
          ),
        ],
      );
    },
  );
  return confirmed == true;
}

class _RestoreConfirmDialog extends StatefulWidget {
  const _RestoreConfirmDialog({
    required this.date,
    required this.size,
    this.previewFuture,
  });

  final String date;
  final String size;
  final Future<BackupPreview?>? previewFuture;

  @override
  State<_RestoreConfirmDialog> createState() => _RestoreConfirmDialogState();
}

class _RestoreConfirmDialogState extends State<_RestoreConfirmDialog> {
  BackupPreview? _preview;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    final future = widget.previewFuture;
    if (future == null) return;
    // The preview is informational, but the restore waits for it: confirming
    // while it is still being read would skip the very information this dialog
    // was opened to show. A failed preview still enables the restore.
    _loading = true;
    future.then(
      (preview) {
        if (!mounted) return;
        setState(() {
          _preview = preview;
          _loading = false;
        });
      },
      onError: (Object _, StackTrace __) {
        if (!mounted) return;
        setState(() => _loading = false);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final preview = _preview;
    return AlertDialog(
      backgroundColor: colors.card,
      title: Text(l10n.restoreEncryptedBackup),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.restoreBackupConfirm(widget.date, widget.size)),
          if (widget.previewFuture != null) ...[
            const SizedBox(height: 12),
            if (_loading)
              Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(l10n.restoreBackupPreviewLoading)),
                ],
              )
            else if (preview == null)
              Text(l10n.restoreBackupPreviewUnavailable)
            else
              Text(
                l10n.restoreBackupPreview(
                  preview.countFor(StorageConfig.documentsDir),
                  preview.countFor(StorageConfig.attachmentsDir),
                  preview.countFor(StorageConfig.metadataDir),
                  preview.countFor(StorageConfig.trashDir),
                ),
              ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _loading ? null : () => Navigator.pop(context, true),
          child: Text(l10n.restore),
        ),
      ],
    );
  }
}
