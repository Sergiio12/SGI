// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import 'package:second_brain/config/design/app_colors.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import '../core/global_exception_manager.dart';
import '../services/interfaces/storage_service_interface.dart';
import '../utils/byte_format.dart';
import '../utils/notification_service_v2.dart';
import '../utils/temporary_file_cleanup.dart';
import 'secure_attachment_image.dart';
import 'app_chrome.dart';

enum FileType { image, text, pdf, other }

FileType _detectFileType(String fileName) {
  final ext = fileName.split('.').last.toLowerCase();
  switch (ext) {
    case 'png':
    case 'jpg':
    case 'jpeg':
    case 'gif':
    case 'webp':
    case 'bmp':
      return FileType.image;
    case 'txt':
    case 'md':
    case 'csv':
    case 'log':
    case 'json':
    case 'xml':
    case 'yaml':
    case 'yml':
    case 'cfg':
    case 'ini':
      return FileType.text;
    case 'pdf':
      return FileType.pdf;
    default:
      return FileType.other;
  }
}

class FileViewer extends StatelessWidget {
  final Uint8List? fileBytes;
  final IStorageService? _storage;
  final String? _securePath;
  final int? _sizeBytes;
  final String fileName;

  const FileViewer({
    super.key,
    required Uint8List this.fileBytes,
    required this.fileName,
  }) : _storage = null,
       _securePath = null,
       _sizeBytes = null;

  const FileViewer.secure(
    this._storage,
    this._securePath,
    this._sizeBytes, {
    super.key,
    required this.fileName,
  }) : fileBytes = null;

  static Future<void> show(
    BuildContext context,
    List<int> fileBytes,
    String fileName,
  ) {
    return Navigator.push<void>(
      context,
      appChromeRoute<void>(
        builder: (_) => FileViewer(
          fileBytes: fileBytes is Uint8List
              ? fileBytes
              : Uint8List.fromList(fileBytes),
          fileName: fileName,
        ),
      ),
    );
  }

  /// Opens a stored attachment without decrypting it into memory before the
  /// route is pushed. Large files are only decrypted when an external viewer
  /// actually needs them.
  static Future<void> showSecure(
    BuildContext context,
    IStorageService storage,
    String securePath,
    String fileName, {
    int? sizeBytes,
  }) {
    return Navigator.push<void>(
      context,
      appChromeRoute<void>(
        builder: (_) => FileViewer.secure(
          storage,
          securePath,
          sizeBytes,
          fileName: fileName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final type = _detectFileType(fileName);
    return Scaffold(
      backgroundColor: type == FileType.image
          ? Colors.black
          : colors.scaffoldBackground,
      appBar: AppBar(
        title: Text(fileName, style: const TextStyle(fontSize: 16)),
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_new),
            tooltip: l10n.fileOpenExternally,
            onPressed: () => _openExternal(context),
          ),
        ],
      ),
      body: SafeArea(top: false, child: _buildBody(context, type)),
    );
  }

  Widget _buildBody(BuildContext context, FileType type) {
    switch (type) {
      case FileType.image:
        final securePath = _securePath;
        if (securePath != null) {
          final size = _sizeBytes;
          if (size != null &&
              size > IStorageService.maxAttachmentPreviewBytes) {
            return _buildErrorView(
              context,
              message: AppLocalizations.of(context).fileTooLarge,
              colors: BrainColors.of(context),
            );
          }
          return InteractiveViewer(
            minScale: 0.5,
            maxScale: 5.0,
            child: Center(
              child: SecureAttachmentImage(
                path: securePath,
                fit: BoxFit.contain,
              ),
            ),
          );
        }
        return _buildImageViewer();
      case FileType.text:
        final storage = _storage;
        final securePath = _securePath;
        if (storage != null && securePath != null) {
          return _SecureTextBody(storage: storage, securePath: securePath);
        }
        return _buildTextViewer(context);
      case FileType.pdf:
      case FileType.other:
        return _buildFileInfo(context);
    }
  }

  Widget _buildImageViewer() {
    return InteractiveViewer(
      minScale: 0.5,
      maxScale: 5.0,
      child: Center(
        child: Image.memory(
          fileBytes ?? Uint8List(0),
          fit: BoxFit.contain,
          cacheWidth: 2048,
          excludeFromSemantics: true,
          errorBuilder: (context, _, __) {
            final colors = BrainColors.of(context);
            return _buildErrorView(context, colors: colors);
          },
        ),
      ),
    );
  }

  Widget _buildTextViewer(BuildContext context) {
    final colors = BrainColors.of(context);
    try {
      final text = utf8.decode(fileBytes ?? Uint8List(0), allowMalformed: true);
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SelectableText(
          text,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 13,
            color: colors.textPrimary,
            height: 1.5,
          ),
        ),
      );
    } catch (_) {
      return _buildErrorView(
        context,
        message: AppLocalizations.of(context).fileReadError,
        colors: colors,
      );
    }
  }

  Widget _buildFileInfo(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final size = _sizeBytes ?? fileBytes?.length ?? 0;
    final ext = fileName.split('.').last.toUpperCase();

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                Icons.insert_drive_file,
                size: 40,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              fileName,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              '$ext · ${formatBytes(size)}',
              style: TextStyle(fontSize: 14, color: colors.textSecondary),
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: () => _openExternal(context),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: Text(l10n.fileOpenWithApp),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorView(
    BuildContext context, {
    String? message,
    required BrainColors colors,
  }) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.broken_image_outlined, size: 64, color: colors.red),
          const SizedBox(height: 16),
          Text(
            message ?? l10n.fileCannotPreview,
            style: TextStyle(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }

  Future<void> _openExternal(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final renderObject = context.findRenderObject();
    final shareOrigin = renderObject is RenderBox
        ? renderObject.localToGlobal(Offset.zero) & renderObject.size
        : null;
    File? temporaryFile;
    try {
      final tempDir = await getTemporaryDirectory();
      final previewDir = Directory('${tempDir.path}/sgi_decrypted_previews');
      await previewDir.create(recursive: true);
      final extensionStart = fileName.lastIndexOf('.');
      final candidateExtension = extensionStart < 0
          ? ''
          : fileName.substring(extensionStart).toLowerCase();
      final safeExtension =
          RegExp(r'^\.[a-z0-9]{1,10}$').hasMatch(candidateExtension)
          ? candidateExtension
          : '';
      final previewFile = File(
        '${previewDir.path}/${const Uuid().v4()}$safeExtension',
      );
      temporaryFile = previewFile;
      try {
        final storage = _storage;
        final securePath = _securePath;
        if (storage != null && securePath != null) {
          await storage.decryptAttachmentToFile(securePath, previewFile.path);
        } else {
          await previewFile.writeAsBytes(
            fileBytes ?? Uint8List(0),
            flush: true,
          );
        }
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(previewFile.path)],
            subject: fileName,
            sharePositionOrigin: shareOrigin,
          ),
        );
      } finally {
        // Share targets may finish reading the temporary content URI after the
        // chooser closes; keep it briefly, outside app storage/backups.
        scheduleTemporaryPlaintextDeletion(previewFile);
      }
      temporaryFile = null;
    } catch (error, stack) {
      GlobalExceptionManager.instance.record(
        error,
        stack,
        source: GlobalErrorSource.handledOperation,
        showBanner: false,
      );
      final file = temporaryFile;
      if (file != null) {
        try {
          if (await file.exists()) await file.delete();
        } catch (cleanupError, cleanupStack) {
          GlobalExceptionManager.instance.record(
            cleanupError,
            cleanupStack,
            source: GlobalErrorSource.handledOperation,
            showBanner: false,
          );
        }
      }
      if (context.mounted) showErrorDialog(l10n.fileOpenFailed);
    }
  }
}

class _SecureTextBody extends StatefulWidget {
  const _SecureTextBody({required this.storage, required this.securePath});

  final IStorageService storage;
  final String securePath;

  @override
  State<_SecureTextBody> createState() => _SecureTextBodyState();
}

class _SecureTextBodyState extends State<_SecureTextBody> {
  late Future<List<int>?> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.storage.loadAttachmentPreview(widget.securePath);
  }

  @override
  void didUpdateWidget(covariant _SecureTextBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.securePath != widget.securePath) {
      _future = widget.storage.loadAttachmentPreview(widget.securePath);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return FutureBuilder<List<int>?>(
      future: _future,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (snapshot.hasError || bytes == null || bytes.isEmpty) {
          return Center(
            child: Text(
              AppLocalizations.of(context).fileReadError,
              style: TextStyle(color: colors.textSecondary),
            ),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: SelectableText(
            utf8.decode(bytes, allowMalformed: true),
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 13,
              color: colors.textPrimary,
              height: 1.5,
            ),
          ),
        );
      },
    );
  }
}
