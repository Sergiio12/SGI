// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart' as fp;
import 'package:uuid/uuid.dart';
import 'package:second_brain/l10n/app_localizations.dart';

import '../../config/design/app_colors.dart';
import '../../models/note.dart';
import '../../models/tag.dart';
import '../../utils/byte_format.dart';
import '../../utils/logging.dart';
import '../../utils/note_colors.dart';
import '../../utils/notification_service_v2.dart';
import '../../providers/notes_provider.dart';
import '../../providers/projects_provider.dart';
import '../../providers/tags_provider.dart';
import '../../services/interfaces/storage_service_interface.dart';
import '../../widgets/field_error_text.dart';
import '../../widgets/color_spectrum_picker.dart';
import '../../widgets/file_viewer.dart';
import '../../widgets/note_editor/modals/tag_manager_picker_modal.dart';
import '../../widgets/notebook_picker.dart';
import '../../widgets/save_status_badge.dart';
import '../../providers/settings_provider.dart';

enum _NoteMenuAction { save, pin, favorite, delete }

class NoteEditorScreen extends StatefulWidget {
  final String? noteId;
  final String? initialProjectId;

  const NoteEditorScreen({super.key, this.noteId, this.initialProjectId});

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen>
    with WidgetsBindingObserver {
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  final _titleFocusNode = FocusNode();

  String _emoji = '📝';
  String? _projectId;
  bool _isPinned = false;
  bool _isFavorite = false;
  int _colorValue = 0xFF1E1E2E;
  Set<String> _tagIds = {};
  List<NoteAttachment> _attachments = [];
  final Set<String> _newAttachmentPaths = {};
  String _notebook = 'General';
  bool _isUploading = false;
  String? _uploadError;
  String? _titleError;
  final GlobalKey _titleFieldKey = GlobalKey();

  String _initialTitle = '';
  String _initialContent = '';
  String _initialEmoji = '📝';
  bool _initialPinned = false;
  bool _initialFavorite = false;
  int _initialColorValue = 0xFF1E1E2E;
  String? _initialProjectId;
  Set<String> _initialTagIds = {};
  List<NoteAttachment> _initialAttachments = [];
  String _initialNotebook = 'General';

  Timer? _autosaveTimer;
  String? _savedNoteId;
  bool _isSaving = false;
  Future<bool>? _saveInFlight;
  late final IStorageService _storage;

  /// Keeps the note list of a project in sync when the note is linked from
  /// here.
  Future<void> _syncProjectLink({
    required String? projectId,
    required String noteId,
    bool linked = true,
  }) async {
    if (projectId == null) return;
    try {
      await context.read<ProjectsProvider>().syncItemLink(
        projectId: projectId,
        noteId: noteId,
        linked: linked,
      );
    } catch (error, stack) {
      AppLogger().error(
        'Could not sync the note link with its project',
        error: error,
        stack: stack,
        category: LogCategory.provider,
      );
    }
  }

  bool _lastDirty = false;

  bool get _isEditing => widget.noteId != null || _savedNoteId != null;

  bool get _hasUnsavedChanges {
    if (_isEditing) {
      return _titleController.text.trim() != _initialTitle ||
          _contentController.text != _initialContent ||
          _emoji != _initialEmoji ||
          _notebook != _initialNotebook ||
          _projectId != _initialProjectId ||
          _isPinned != _initialPinned ||
          _isFavorite != _initialFavorite ||
          _colorValue != _initialColorValue ||
          _tagIds.length != _initialTagIds.length ||
          !_tagIds.every(_initialTagIds.contains) ||
          !_listEquals(_attachments, _initialAttachments);
    }
    return _titleController.text.isNotEmpty ||
        _contentController.text.isNotEmpty ||
        _emoji != '📝' ||
        _isPinned ||
        _isFavorite ||
        _colorValue != 0xFF1E1E2E ||
        _tagIds.isNotEmpty ||
        _attachments.isNotEmpty ||
        _notebook != 'General' ||
        _projectId != _initialProjectId;
  }

  bool get _showSaveButton => !_isEditing || _hasUnsavedChanges;

  bool _listEquals<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _onFieldChanged() {
    final dirty = _hasUnsavedChanges;
    // Rebuild on every keystroke while dirty: _lastDirty can go stale when a
    // non-text control reverts the form to clean without any typing.
    if (dirty || _lastDirty) {
      _lastDirty = dirty;
      setState(() {});
    }
  }

  void _captureNoteAsInitial(Note note) {
    _initialTitle = note.title;
    _initialContent = note.content;
    _initialEmoji = note.emoji;
    _initialPinned = note.isPinned;
    _initialFavorite = note.isFavorite;
    _initialColorValue = note.colorValue;
    _initialTagIds = Set.from(note.tags);
    _initialAttachments = List.from(note.attachments);
    _initialNotebook = note.notebook;
    _initialProjectId = note.projectId;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _storage = context.read<IStorageService>();
    _titleController.addListener(_onFieldChanged);
    _contentController.addListener(_onFieldChanged);
    if (!_isEditing) {
      _projectId = widget.initialProjectId;
      _initialProjectId = widget.initialProjectId;
    }
    _autosaveTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _autosave(),
    );
    if (!_isEditing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _titleFocusNode.requestFocus();
      });
    }
    if (_isEditing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final note = context.read<NotesProvider>().getNoteById(widget.noteId!);
        if (note != null) {
          _initialTitle = note.title;
          _initialContent = note.content;
          _initialEmoji = note.emoji;
          _initialPinned = note.isPinned;
          _initialFavorite = note.isFavorite;
          _initialColorValue = note.colorValue;
          _initialTagIds = Set.from(note.tags);
          _initialAttachments = List.from(note.attachments);
          _initialNotebook = note.notebook;
          _initialProjectId = note.projectId;
          setState(() {
            _titleController.text = note.title;
            _contentController.text = note.content;
            _notebook = note.notebook;
            _emoji = note.emoji;
            _projectId = note.projectId;
            _isPinned = note.isPinned;
            _isFavorite = note.isFavorite;
            _colorValue = note.colorValue;
            _tagIds = Set.from(note.tags);
            _attachments = List.from(note.attachments);
          });
        }
      });
    }
  }

  Future<void> _deleteUnreferencedNewAttachments(
    List<NoteAttachment> keep,
  ) async {
    if (_newAttachmentPaths.isEmpty) return;
    final keepPaths = keep.map((attachment) => attachment.path).toSet();
    final toDelete = _newAttachmentPaths
        .where((path) => !keepPaths.contains(path))
        .toList();
    _newAttachmentPaths.clear();
    for (final path in toDelete) {
      try {
        await _storage.deleteAttachment(path);
      } catch (error, stack) {
        AppLogger().warning(
          'Could not remove an unsaved note attachment',
          category: LogCategory.storage,
          error: error,
          stack: stack,
        );
      }
    }
  }

  void _removeAttachment(NoteAttachment attachment) {
    setState(
      () => _attachments.removeWhere((item) => item.id == attachment.id),
    );
    // While a save is in flight the snapshot it owns may still reference this
    // path. Leave the deletion to the save completion, which checks the
    // current attachment list.
    if (_saveInFlight == null && _newAttachmentPaths.remove(attachment.path)) {
      unawaited(_storage.deleteAttachment(attachment.path));
    }
  }

  Future<bool> _onWillPop() async {
    final colors = BrainColors.of(context);
    if (!_hasUnsavedChanges) return true;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.card,
        title: Text(AppLocalizations.of(ctx).discardTitle),
        content: Text(AppLocalizations.of(ctx).discardContent),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLocalizations.of(ctx).cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'discard'),
            style: TextButton.styleFrom(foregroundColor: colors.textPrimary),
            child: Text(AppLocalizations.of(ctx).discard),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: Text(AppLocalizations.of(ctx).save),
          ),
        ],
      ),
    );
    if (result == 'save') {
      // _save pops the route on success; returning false avoids a second pop.
      await _save();
      return false;
    }
    if (result == 'discard') {
      await _deleteUnreferencedNewAttachments(const []);
      return true;
    }
    return false;
  }

  void _autosave() {
    if (!context.read<SettingsProvider>().notesAutosaveEnabled) return;
    // A new note with no title must not be saved as an empty-title note; the
    // back guard will ask the user before discarding it.
    if (!_isEditing && _titleController.text.trim().isEmpty) return;
    if (!_hasUnsavedChanges || !mounted) return;
    unawaited(_performSave(silent: true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The draft only reaches storage through the autosave; write it before the
    // OS can kill the process. Same contract as the diary editor.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      if (mounted &&
          context.read<SettingsProvider>().notesAutosaveEnabled &&
          (_isEditing || _titleController.text.trim().isNotEmpty) &&
          _hasUnsavedChanges) {
        unawaited(_performSave(silent: true));
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autosaveTimer?.cancel();
    // While a save is in flight it owns these paths: deleting them here could
    // race the note that is about to reference them.
    if (_saveInFlight == null) {
      unawaited(_deleteUnreferencedNewAttachments(const []));
    }
    _titleController.removeListener(_onFieldChanged);
    _contentController.removeListener(_onFieldChanged);
    _titleController.dispose();
    _contentController.dispose();
    _titleFocusNode.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_titleController.text.trim().isEmpty) {
      setState(() => _titleError = AppLocalizations.of(context).titleRequired);
      revealValidationError(_titleFieldKey, focusNode: _titleFocusNode);
      return;
    }
    var saved = await _performSave(silent: false);
    // A save already in flight may have captured older text. Give the latest
    // keystrokes one more pass before closing.
    if (saved && mounted && _hasUnsavedChanges) {
      saved = await _performSave(silent: false);
    }
    if (saved && mounted) Navigator.pop(context);
  }

  Future<bool> _performSave({bool silent = false}) {
    final inFlight = _saveInFlight;
    if (inFlight != null) return inFlight;

    late final Future<bool> future;
    future = _performSaveInternal(silent: silent).whenComplete(() {
      if (identical(_saveInFlight, future)) _saveInFlight = null;
    });
    _saveInFlight = future;
    return future;
  }

  Future<bool> _performSaveInternal({required bool silent}) async {
    if (mounted) setState(() => _isSaving = true);

    try {
      final provider = context.read<NotesProvider>();
      final notebook = _notebook.trim().isEmpty ? 'General' : _notebook.trim();
      final title = _titleController.text.trim();
      final content = _contentController.text;
      final attachments = List<NoteAttachment>.from(_attachments);
      final tags = _tagIds.toList();

      final noteId = _savedNoteId ?? widget.noteId;
      if (noteId != null) {
        final note = provider.getNoteById(noteId);
        if (note == null) return false;
        final previousProjectId = note.projectId;
        final updated = note.copyWith(
          title: title,
          content: content,
          attachments: attachments,
          notebook: notebook,
          emoji: _emoji,
          projectId: _projectId,
          clearProjectId: _projectId == null,
          isPinned: _isPinned,
          isFavorite: _isFavorite,
          colorValue: _colorValue,
          tags: tags,
        );
        if (!await provider.updateNote(updated)) return false;
        await _deleteUnreferencedNewAttachments(
          List<NoteAttachment>.from(_attachments),
        );
        // The project keeps the list of its notes.
        if (previousProjectId != _projectId) {
          await _syncProjectLink(
            projectId: previousProjectId,
            noteId: note.id,
            linked: false,
          );
          await _syncProjectLink(projectId: _projectId, noteId: note.id);
        }
        if (mounted) {
          setState(() => _captureNoteAsInitial(updated));
        }
      } else {
        final result = await provider.addNote(
          title: title,
          content: content,
          attachments: attachments,
          notebook: notebook,
          emoji: _emoji,
          projectId: _projectId,
          isPinned: _isPinned,
          isFavorite: _isFavorite,
          colorValue: _colorValue,
          tags: tags,
        );
        final created = result.valueOrNull;
        if (created == null) return false;
        await _deleteUnreferencedNewAttachments(
          List<NoteAttachment>.from(_attachments),
        );
        await _syncProjectLink(projectId: _projectId, noteId: created.id);
        // The editor may have been popped while the save was in flight.
        if (mounted) {
          setState(() {
            _savedNoteId = created.id;
            _captureNoteAsInitial(created);
          });
        }
      }

      if (!silent && mounted) {
        showSuccessNotification(AppLocalizations.of(context).noteSaved);
      }
      return true;
    } catch (error, stack) {
      AppLogger().error(
        'Could not save the note',
        error: error,
        stack: stack,
        category: LogCategory.provider,
      );
      return false;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _pickFiles() async {
    try {
      setState(() {
        _isUploading = true;
        _uploadError = null;
      });

      final pickedFiles = await fp.FilePicker.pickFiles();
      if (!mounted) return;
      if (pickedFiles.isEmpty) {
        setState(() => _isUploading = false);
        return;
      }

      final storage = context.read<IStorageService>();
      final uuid = const Uuid();
      int successCount = 0;
      int failCount = 0;
      var storageFull = false;

      for (final file in pickedFiles) {
        try {
          final size = await file.length();
          if (size == null || size > IStorageService.maxAttachmentBytes) {
            failCount++;
            continue;
          }
          final sourcePath = file.path;
          final String securePath;
          if (sourcePath != null) {
            // Stream from the picker path instead of duplicating the bytes in
            // memory; only fall back to buffered bytes when no path exists.
            securePath = await storage.saveAttachmentFromFile(
              file.name,
              sourcePath,
            );
          } else {
            final selectedBytes = await file.readAsBytes();
            securePath = await storage.saveAttachment(file.name, selectedBytes);
          }
          _newAttachmentPaths.add(securePath);

          if (!mounted) return;
          setState(() {
            _attachments.add(
              NoteAttachment(
                id: uuid.v4(),
                fileName: file.name,
                path: securePath,
                size: size,
              ),
            );
          });
          successCount++;
        } on AttachmentStorageLimitException {
          storageFull = true;
          failCount++;
        } catch (error, stack) {
          AppLogger().warning(
            'Could not encrypt selected note attachment',
            category: LogCategory.storage,
            error: error,
            stack: stack,
          );
          failCount++;
        }
      }

      if (!mounted) return;
      setState(() => _isUploading = false);

      final l10n = AppLocalizations.of(context);
      if (storageFull) {
        setState(() => _uploadError = l10n.attachmentStorageFull);
      } else if (failCount > 0 && successCount > 0) {
        showWarningDialog(l10n.filesUploadedSummary(successCount, failCount));
      } else if (failCount > 0) {
        setState(() => _uploadError = l10n.filesUploadFailed(failCount));
      } else if (successCount > 0) {
        showSuccessNotification(l10n.filesAttached(successCount));
      }
    } catch (error, stack) {
      AppLogger().warning(
        'Note attachment picker failed',
        category: LogCategory.storage,
        error: error,
        stack: stack,
      );
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _isUploading = false;
        _uploadError = l10n.notificationErrorFilePickUnexpected;
      });
    }
  }

  Future<void> _openAttachment(NoteAttachment attachment) async {
    try {
      if (!mounted) return;
      await FileViewer.showSecure(
        context,
        _storage,
        attachment.path,
        attachment.fileName,
        sizeBytes: attachment.size,
      );
    } on AttachmentTooLargeException {
      if (mounted) {
        showErrorDialog(AppLocalizations.of(context).fileTooLarge);
      }
    } catch (error, stack) {
      AppLogger().warning(
        'Could not decrypt note attachment for preview',
        category: LogCategory.storage,
        error: error,
        stack: stack,
      );
      if (mounted) {
        showErrorDialog(AppLocalizations.of(context).fileReadError);
      }
    }
  }

  IconData _fileIcon(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    switch (ext) {
      case 'pdf':
        return Icons.picture_as_pdf;
      case 'doc':
      case 'docx':
        return Icons.description;
      case 'xls':
      case 'xlsx':
        return Icons.table_chart;
      case 'png':
      case 'jpg':
      case 'jpeg':
      case 'gif':
      case 'webp':
        return Icons.image;
      case 'mp4':
      case 'mov':
      case 'avi':
        return Icons.videocam;
      case 'mp3':
      case 'wav':
      case 'aac':
        return Icons.audiotrack;
      case 'zip':
      case 'rar':
      case '7z':
        return Icons.folder_zip;
      case 'txt':
        return Icons.article;
      default:
        return Icons.attach_file;
    }
  }

  Color _fileColor(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    switch (ext) {
      case 'pdf':
        return Colors.redAccent;
      case 'doc':
      case 'docx':
        return Colors.blueAccent;
      case 'xls':
      case 'xlsx':
        return Colors.greenAccent;
      case 'png':
      case 'jpg':
      case 'jpeg':
      case 'gif':
      case 'webp':
        return Colors.cyanAccent;
      default:
        return BrainColors.of(context).accent;
    }
  }

  Future<void> _showNotebookPicker() async {
    final selected = await showNotebookPickerModal(
      context,
      selectedNotebook: _notebook,
    );
    if (!mounted) return;
    if (selected != null) {
      setState(() => _notebook = selected);
    }
  }

  Future<void> _showTagPicker() async {
    final selected = await showTagManagerPickerModal(context, _tagIds);
    if (!mounted) return;
    setState(() => _tagIds = selected);
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: colors.scaffoldBackground,
        appBar: AppBar(
          backgroundColor: colors.scaffoldBackground,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: () => Navigator.maybePop(context),
          ),
          titleSpacing: 0,
          title: Text(
            _isEditing ? l10n.editNote : l10n.createNote,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: colors.textPrimary,
            ),
          ),
          actions: [
            SaveStatusBadge(
              isSaving: _isSaving,
              hasChanges: _hasUnsavedChanges,
              savedLabel: l10n.diarySaved,
              unsavedLabel: l10n.diaryUnsaved,
              savingLabel: l10n.saving,
              onTap: _showSaveButton && !_isSaving ? _save : null,
            ),
            IconButton(
              icon: Badge(
                isLabelVisible: _attachments.isNotEmpty,
                label: Text('${_attachments.length}'),
                child: const Icon(Icons.attach_file_rounded),
              ),
              tooltip: l10n.attachments,
              onPressed: _showAttachmentsSheet,
            ),
            PopupMenuButton<_NoteMenuAction>(
              tooltip: l10n.moreOptions,
              icon: Icon(Icons.more_vert_rounded, color: colors.textSecondary),
              color: colors.card,
              onSelected: _onMenuAction,
              itemBuilder: (context) => [
                if (_showSaveButton)
                  PopupMenuItem(
                    value: _NoteMenuAction.save,
                    child: _menuRow(Icons.save_outlined, l10n.save, colors),
                  ),
                PopupMenuItem(
                  value: _NoteMenuAction.pin,
                  child: _menuRow(
                    _isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                    _isPinned ? l10n.unpin : l10n.pin,
                    colors,
                  ),
                ),
                PopupMenuItem(
                  value: _NoteMenuAction.favorite,
                  child: _menuRow(
                    _isFavorite ? Icons.favorite : Icons.favorite_outline,
                    _isFavorite
                        ? l10n.removeFromFavorites
                        : l10n.addToFavorites,
                    colors,
                  ),
                ),
                if (_isEditing)
                  PopupMenuItem(
                    value: _NoteMenuAction.delete,
                    child: _menuRow(
                      Icons.delete_outline,
                      l10n.delete,
                      colors,
                      color: colors.red,
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(
          top: false,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.center,
                colors: [
                  colors.accent.withValues(alpha: 0.08),
                  Colors.transparent,
                ],
              ),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildTitleRow(),
                          const SizedBox(height: 14),
                          _buildMetaChips(),
                          const SizedBox(height: 14),
                          Divider(height: 1, color: colors.hairline),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                        child: _buildContentEditor(),
                      ),
                    ),
                    _buildFormattingToolbar(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _menuRow(
    IconData icon,
    String label,
    BrainColors colors, {
    Color? color,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color ?? colors.textSecondary),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: color ?? colors.textPrimary,
          ),
        ),
      ],
    );
  }

  void _onMenuAction(_NoteMenuAction action) {
    switch (action) {
      case _NoteMenuAction.save:
        unawaited(_save());
        break;
      case _NoteMenuAction.pin:
        setState(() => _isPinned = !_isPinned);
        break;
      case _NoteMenuAction.favorite:
        setState(() => _isFavorite = !_isFavorite);
        break;
      case _NoteMenuAction.delete:
        unawaited(_deleteNote());
        break;
    }
  }

  Future<void> _deleteNote() async {
    final colors = BrainColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.card,
        title: Text(
          '${AppLocalizations.of(ctx).delete} ${AppLocalizations.of(ctx).note}',
          style: TextStyle(color: colors.textPrimary),
        ),
        content: Text(
          AppLocalizations.of(ctx).moveToTrashBody,
          style: TextStyle(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(ctx).cancel,
              style: TextStyle(color: colors.textSecondary),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: colors.red,
              foregroundColor: BrainColors.readableOn(colors.red),
            ),
            child: Text(AppLocalizations.of(ctx).delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _performSave(silent: true);
    if (!mounted) return;
    final provider = context.read<NotesProvider>();
    final noteId = _savedNoteId ?? widget.noteId;
    if (noteId == null) return;
    final deleted = await provider.deleteNote(noteId);
    if (!deleted || !mounted) return;
    showSuccessNotification(
      AppLocalizations.of(context).noteDeleted,
      actionLabel: AppLocalizations.of(context).undo,
      onAction: () => provider.restoreNote(noteId),
    );
    Navigator.pop(context);
  }

  Widget _buildTitleRow() {
    final colors = BrainColors.of(context);
    return Row(
      children: [
        Icon(Icons.edit_note_rounded, size: 28, color: colors.accentText),
        const SizedBox(width: 10),
        Expanded(
          child: KeyedSubtree(
            key: _titleFieldKey,
            child: TextField(
              selectAllOnFocus: false,
              textInputAction: TextInputAction.next,
              controller: _titleController,
              focusNode: _titleFocusNode,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                color: colors.textPrimary,
              ),
              decoration: validationErrorDecoration(
                context,
                InputDecoration(
                  hintText: AppLocalizations.of(context).noteTitleHint,
                  hintStyle: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: colors.textTertiary,
                  ),
                  border: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                ),
                _titleError,
              ),
              onChanged: (_) {
                if (_titleError != null) {
                  setState(() => _titleError = null);
                }
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMetaChips() {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final tagsProv = context.watch<TagsProvider>();
    final tagNames = _tagIds
        .map((id) => tagsProv.getById(id))
        .whereType<Tag>()
        .map((tag) => tag.name)
        .toList();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _MetaChip(
          icon: Icons.menu_book_outlined,
          label: l10n.notebook,
          value: _notebook,
          color: colors.textSecondary,
          valueColor: colors.accentText,
          onTap: _showNotebookPicker,
        ),
        _MetaChip(
          icon: Icons.label_outline_rounded,
          label: '',
          value: tagNames.isEmpty ? l10n.tags : tagNames.join(', '),
          color: colors.textSecondary,
          valueColor: colors.textPrimary,
          onTap: _showTagPicker,
        ),
        _ColorDot(colorValue: _colorValue, onTap: _showColorPicker),
      ],
    );
  }

  Widget _buildFormattingToolbar() {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    Widget action(IconData icon, String tooltip, VoidCallback onPressed) {
      return Expanded(
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Icon(icon, size: 21, color: colors.textSecondary),
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minHeight: 44),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            action(
              Icons.format_bold_rounded,
              l10n.noteFormatBold,
              () => _wrapSelection('**', '**'),
            ),
            action(
              Icons.format_italic_rounded,
              l10n.noteFormatItalic,
              () => _wrapSelection('*', '*'),
            ),
            action(
              Icons.format_underlined_rounded,
              l10n.noteFormatUnderline,
              () => _wrapSelection('<u>', '</u>'),
            ),
            action(
              Icons.format_list_bulleted_rounded,
              l10n.noteFormatBullet,
              () => _prefixSelectionLines('• '),
            ),
            action(
              Icons.check_box_outlined,
              l10n.noteFormatChecklist,
              () => _prefixSelectionLines('☐ '),
            ),
            action(
              Icons.title_rounded,
              l10n.noteFormatHeading,
              () => _prefixSelectionLines('# '),
            ),
            action(
              Icons.image_outlined,
              l10n.noteFormatImage,
              () => unawaited(_pickFiles()),
            ),
          ],
        ),
      ),
    );
  }

  (int, int) _selectionRange(TextEditingValue value) {
    final text = value.text;
    final selection = value.selection;
    var start = selection.isValid ? selection.start : text.length;
    var end = selection.isValid ? selection.end : text.length;
    if (start < 0) start = 0;
    if (end < 0) end = 0;
    if (start > text.length) start = text.length;
    if (end > text.length) end = text.length;
    return start <= end ? (start, end) : (end, start);
  }

  void _wrapSelection(String before, String after) {
    final value = _contentController.value;
    final text = value.text;
    final (selectionStart, selectionEnd) = _selectionRange(value);
    final selected = text.substring(selectionStart, selectionEnd);
    final replacement = '$before$selected$after';
    final updated = text.replaceRange(
      selectionStart,
      selectionEnd,
      replacement,
    );
    final cursor = selected.isEmpty
        ? selectionStart + before.length
        : selectionStart + replacement.length;
    _contentController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }

  void _prefixSelectionLines(String prefix) {
    final value = _contentController.value;
    final text = value.text;
    final (selectionStart, selectionEnd) = _selectionRange(value);
    final lineStart = selectionStart == 0
        ? 0
        : text.lastIndexOf('\n', selectionStart - 1) + 1;
    final nextBreak = text.indexOf('\n', selectionEnd);
    final lineEnd = nextBreak == -1 ? text.length : nextBreak;
    final block = text.substring(lineStart, lineEnd);
    final transformed = block
        .split('\n')
        .map((line) => line.startsWith(prefix) ? line : '$prefix$line')
        .join('\n');
    final updated = text.replaceRange(lineStart, lineEnd, transformed);
    final cursor = lineStart + transformed.length;
    _contentController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }

  Future<void> _showColorPicker() async {
    final colors = BrainColors.of(context);
    final currentColor = _colorValue;
    final result = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: colors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  AppLocalizations.of(ctx).noteColor,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                _NoteColorPicker(
                  selectedColorValue: currentColor,
                  onColorChanged: (v) => Navigator.pop(ctx, v),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (result != null && mounted) {
      setState(() => _colorValue = result);
    }
  }

  Widget _buildContentEditor() {
    final colors = BrainColors.of(context);
    final noteColor = _colorValue == defaultNoteColorValue
        ? colors.accent
        : Color(_colorValue);
    return TextField(
      selectAllOnFocus: false,
      controller: _contentController,
      style: TextStyle(fontSize: 15.5, color: colors.textPrimary, height: 1.55),
      cursorColor: noteColor,
      decoration: InputDecoration(
        hintText: AppLocalizations.of(context).noteContentHint,
        hintStyle: TextStyle(
          fontSize: 15.5,
          color: colors.textTertiary,
        ),
        border: InputBorder.none,
        filled: false,
        contentPadding: EdgeInsets.zero,
      ),
      expands: true,
      minLines: null,
      maxLines: null,
      textAlignVertical: TextAlignVertical.top,
      keyboardType: TextInputType.multiline,
    );
  }

  Future<void> _showAttachmentsSheet() async {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: colors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            void rebuildSheet() {
              if (ctx.mounted) setSheetState(() {});
            }

            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.7,
              ),
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  20 + MediaQuery.viewInsetsOf(ctx).bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: colors.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Icon(
                          Icons.attach_file_rounded,
                          size: 18,
                          color: colors.accentText,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _attachments.isEmpty
                                ? l10n.attachments
                                : '${l10n.attachments} (${_attachments.length})',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_attachments.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: colors.border),
                        ),
                        child: Text(
                          l10n.noteNoAttachments,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: colors.textSecondary,
                          ),
                        ),
                      )
                    else
                      ..._attachments.map(
                        (a) => _AttachmentTile(
                          attachment: a,
                          icon: _fileIcon(a.fileName),
                          iconColor: _fileColor(a.fileName),
                          formattedSize: formatBytes(a.size),
                          onOpen: () => _openAttachment(a),
                          onRemove: () {
                            _removeAttachment(a);
                            rebuildSheet();
                          },
                        ),
                      ),
                    if (_uploadError != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.error_outline,
                            size: 14,
                            color: colors.dangerText,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _uploadError!,
                              style: TextStyle(
                                color: colors.dangerText,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _isUploading || _isSaving
                            ? null
                            : () async {
                                await _pickFiles();
                                rebuildSheet();
                              },
                        icon: _isUploading
                            ? const SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.upload_file, size: 18),
                        label: Text(
                          _isUploading ? l10n.uploading : l10n.attachFile,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.allowedFormats,
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.textTertiary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _AttachmentTile extends StatelessWidget {
  final NoteAttachment attachment;
  final IconData icon;
  final Color iconColor;
  final String formattedSize;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  const _AttachmentTile({
    required this.attachment,
    required this.icon,
    required this.iconColor,
    required this.formattedSize,
    required this.onOpen,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: colors.surface,
      child: ListTile(
        dense: true,
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: iconColor, size: 22),
        ),
        title: Text(
          attachment.fileName,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          formattedSize,
          style: TextStyle(fontSize: 11, color: colors.textTertiary),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.open_in_new, size: 18),
              tooltip: AppLocalizations.of(context).openFile,
              onPressed: onOpen,
            ),
            IconButton(
              icon: Icon(Icons.close, size: 18, color: colors.red),
              tooltip: AppLocalizations.of(context).removeLabel,
              onPressed: onRemove,
            ),
          ],
        ),
        onTap: onOpen,
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  final int colorValue;
  final VoidCallback onTap;

  const _ColorDot({required this.colorValue, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: l10n.noteColor,
      child: Tooltip(
        message: l10n.noteColor,
        child: Material(
          color: colors.card,
          shape: CircleBorder(
            side: BorderSide(color: colors.border.withValues(alpha: 0.55)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 38,
              height: 38,
              child: Icon(
                Icons.palette_outlined,
                size: 18,
                color: colors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color valueColor;
  final VoidCallback onTap;

  const _MetaChip({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.valueColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final radius = BorderRadius.circular(18);
    return Semantics(
      button: true,
      label: label.isEmpty ? value : '$label: $value',
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.62,
        ),
        child: Material(
          color: colors.card,
          borderRadius: radius,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Container(
              constraints: const BoxConstraints(minHeight: 38),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(
                  color: colors.border.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          if (label.isNotEmpty)
                            TextSpan(
                              text: '$label: ',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: colors.textSecondary,
                              ),
                            ),
                          TextSpan(
                            text: value,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: valueColor,
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoteColorPicker extends StatelessWidget {
  final int selectedColorValue;
  final ValueChanged<int> onColorChanged;

  const _NoteColorPicker({
    required this.selectedColorValue,
    required this.onColorChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ColorChoicePicker(
      values: noteColorChoices,
      selectedValue: selectedColorValue,
      displayColor: notePickerSwatchColor,
      size: 40,
      title: AppLocalizations.of(context).noteColor,
      onChanged: onColorChanged,
    );
  }
}
