// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:file_picker/file_picker.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/diary_provider.dart';
import '../../services/interfaces/storage_service_interface.dart';
import '../../models/diary_entry.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/logging.dart';
import '../../utils/notification_service_v2.dart';
import '../../utils/status_helpers.dart';
import '../../widgets/dispose_on_unmount.dart';
import '../../widgets/entity_gone_view.dart';
import '../../widgets/load_error_screen.dart';
import '../../widgets/save_status_badge.dart';
import '../../widgets/secure_attachment_image.dart';
import 'diary_templates.dart';
import '../../utils/app_pickers.dart';

class _MoodData {
  final String id;
  final String emoji;
  final String label;
  final Color color;
  const _MoodData(this.id, this.emoji, this.label, this.color);
}

const _moods = [
  _MoodData('neutral', '\u{1F610}', 'Neutral', Color(0xFF9CA3AF)),
  _MoodData('happy', '\u{1F60A}', 'Feliz', Color(0xFF10B981)),
  _MoodData('love', '\u{1F970}', 'Amor', Color(0xFFEC4899)),
  _MoodData('excited', '\u{1F929}', 'Emocionado', Color(0xFFF59E0B)),
  _MoodData('grateful', '\u{1F64F}', 'Agradecido', Color(0xFF8B5CF6)),
  _MoodData('sad', '\u{1F622}', 'Triste', Color(0xFF3B82F6)),
  _MoodData('anxious', '\u{1F630}', 'Ansioso', Color(0xFF6366F1)),
  _MoodData('angry', '\u{1F620}', 'Enojado', Color(0xFFEF4444)),
  _MoodData('tired', '\u{1F634}', 'Cansado', Color(0xFF6B7280)),
];

class DiaryEntryScreen extends StatefulWidget {
  final String? entryId;
  final DateTime? prefillDate;

  const DiaryEntryScreen({super.key, this.entryId, this.prefillDate});

  @override
  State<DiaryEntryScreen> createState() => _DiaryEntryScreenState();
}

class _DiaryEntryScreenState extends State<DiaryEntryScreen>
    with WidgetsBindingObserver {
  final _titleController = TextEditingController();
  late QuillController _quillController;
  bool _isEditing = false;
  DiaryEntry? _entry;
  DateTime _selectedDate = DateTime.now();
  String? _selectedMood;
  int _selectedRating = 0;
  bool _hasChanges = false;

  /// Bumped on every change, so a save that was already in flight knows that
  /// the text moved on while it was writing.
  int _changeCounter = 0;
  bool _isSaving = false;
  bool _showMoodRating = false;
  bool _disposed = false;
  bool _isPinned = false;
  List<String> _imagePaths = [];

  /// Paths imported by this screen that are not proven to be referenced by a
  /// saved entry yet.
  final Set<String> _newImagePaths = {};
  List<String> _entryTags = [];
  late final IStorageService _storage;
  final _tagController = TextEditingController();
  late FocusNode _titleFocus;
  late FocusNode _editorFocus;

  int _wordCount = 0;
  int _charCount = 0;
  bool _showToolbar = true;
  bool _showExtraOptions = false;

  OverlayEntry? _tagOverlay;
  final _tagLayerLink = LayerLink();
  List<String> _tagSuggestions = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _storage = context.read<IStorageService>();
    _quillController = QuillController.basic();
    _documentChanges = _quillController.document.changes.listen((_) {
      if (!_disposed) {
        _onEditorChanged();
      }
    });
    if (widget.prefillDate != null) {
      _selectedDate = widget.prefillDate!;
    }
    _titleFocus = FocusNode();
    _editorFocus = FocusNode();
    _editorFocus.addListener(_onEditorFocusChanged);
    _loadEntry();
    _tagController.addListener(_onTagChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _titleController.addListener(_onTitleChanged);
      // Auto-focus después del layout completo para evitar conflicto de insets
      if (widget.entryId == null && !_disposed && mounted) {
        _editorFocus.requestFocus();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The journal loads in the background: if this screen opened before it
    // finished, there was nothing for initState to find. A build always
    // follows, so no setState is needed here.
    if (widget.entryId != null && _entry == null && !_disposed) {
      _loadEntry();
    }
  }

  void _onEditorFocusChanged() {
    if (_editorFocus.hasFocus && _showExtraOptions && mounted) {
      setState(() => _showExtraOptions = false);
    }
  }

  void _onEditorChanged() {
    if (!_hasChanges) _hasChanges = true; // Mutación directa, sin setState
    _changeCounter++;
    _countThrottle?.cancel();
    _countThrottle = Timer(const Duration(milliseconds: 300), () {
      if (!_disposed) {
        _updateCounts();
        if (mounted) setState(() {});
      }
    });
    // The written text was not scheduled for a save: the entry could lose
    // the last words when the app went to the background.
    _scheduleAutoSave();
  }

  /// Marks any non-text field (date, mood, rating, tags, pin, images) dirty.
  /// The save completion compares this counter with the value captured at the
  /// start, so a change made while a save is in flight must increment it too.
  void _markChanged() {
    _hasChanges = true;
    _changeCounter++;
  }

  void _updateCounts() {
    final text = _quillController.document.toPlainText().trim();
    final wc = text.isEmpty ? 0 : text.split(RegExp(r'\s+')).length;
    final cc = text.length;
    if (wc != _wordCount || cc != _charCount) {
      setState(() {
        _wordCount = wc;
        _charCount = cc;
      });
    }
  }

  void _onTitleChanged() {
    if (!_hasChanges && !_disposed) setState(() => _hasChanges = true);
    _changeCounter++;
    // The title is part of the entry: it has to reach the disk too.
    _scheduleAutoSave();
  }

  void _loadEntry() {
    if (widget.entryId == null) return;
    final provider = context.read<DiaryProvider>();
    final entry = provider.getEntryById(widget.entryId!);
    if (entry != null) {
      _entry = entry;
      _selectedDate = entry.date;
      _selectedMood = entry.mood;
      _selectedRating = entry.rating ?? 0;
      _isEditing = true;
      _isPinned = entry.isPinned;
      _imagePaths = List.from(entry.imagePaths);
      _entryTags = List.from(entry.tags);
      if (entry.content.isNotEmpty) {
        try {
          final delta = jsonDecode(entry.content);
          _useController(
            QuillController(
              document: Document.fromJson(delta),
              selection: const TextSelection.collapsed(offset: 0),
            ),
          );
        } catch (_) {
          // Entries created before rich text, or by quick capture, are plain
          // text. Keep that text instead of showing an empty editor and
          // overwriting it on the next save.
          _useController(
            QuillController(
              document: Document.fromJson(_textToDelta(entry.content)),
              selection: const TextSelection.collapsed(offset: 0),
            ),
          );
        }
      }
      _titleController.text = entry.title;
      _hasChanges = false;
      _updateCounts();
    }
  }

  Future<void> _deleteUnreferencedNewImages() async {
    if (_newImagePaths.isEmpty) return;
    final keep = _imagePaths.toSet();
    final toDelete = _newImagePaths.where((path) => !keep.contains(path));
    _newImagePaths.clear();
    for (final path in toDelete) {
      try {
        await _storage.deleteAttachment(path);
      } catch (error, stack) {
        AppLogger().warning(
          'Could not remove an unsaved diary image',
          category: LogCategory.storage,
          error: error,
          stack: stack,
        );
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _autoSaveTimer?.cancel();
    _countThrottle?.cancel();
    _documentChanges?.cancel();
    // An in-flight save owns the paths it captured.
    if (!_isSaving) {
      unawaited(_deleteUnreferencedNewImages());
    }
    _titleController.dispose();
    _quillController.dispose();
    _tagController.dispose();
    _titleFocus.dispose();
    _editorFocus.dispose();
    _removeTagOverlay();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The words written in the editor only reach the disk through the
    // autosave: writing them when the app goes away closes the gap.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      if (_hasChanges && !_disposed) unawaited(_save(silent: true));
    }
  }

  Timer? _autoSaveTimer;
  Timer? _countThrottle;

  /// Live subscription to the current document. Every replacement of
  /// `_quillController` has to go through [_useController]: otherwise the old
  /// controller (and the closure listening to its document) is never released,
  /// and this State stays reachable from a document nobody edits anymore.
  StreamSubscription<void>? _documentChanges;

  void _useController(QuillController controller) {
    _documentChanges?.cancel();
    _quillController.dispose();
    _quillController = controller;
    _documentChanges = controller.document.changes.listen((_) {
      if (!_disposed) _onEditorChanged();
    });
  }

  void _scheduleAutoSave() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(seconds: 5), () {
      if (_hasChanges && !_disposed) unawaited(_save(silent: true));
    });
  }

  Future<bool> _save({bool silent = false}) async {
    if (_isSaving || _disposed) return false;
    setState(() => _isSaving = true);
    final changesAtStart = _changeCounter;

    try {
      final provider = context.read<DiaryProvider>();
      final content = jsonEncode(_quillController.document.toDelta().toJson());
      final title = _titleController.text.trim();
      var saved = false;
      var failureAlreadyReported = false;

      if (_isEditing && _entry != null) {
        final updated = _entry!.copyWith(
          title: title.isNotEmpty ? title : _formatDateTitle(_selectedDate),
          content: content,
          date: _selectedDate,
          mood: _selectedMood,
          rating: _selectedRating > 0 ? _selectedRating : null,
          isPinned: _isPinned,
          imagePaths: _imagePaths,
          tags: _entryTags,
          clearMood: _selectedMood == null,
          clearRating: _selectedRating <= 0,
        );
        saved = await provider.updateEntry(updated);
        if (saved) _entry = updated;
      } else {
        final result = await provider.addEntry(
          title: title.isNotEmpty ? title : _formatDateTitle(_selectedDate),
          content: content,
          date: _selectedDate,
          mood: _selectedMood,
          rating: _selectedRating > 0 ? _selectedRating : null,
          isPinned: _isPinned,
          imagePaths: _imagePaths,
          tags: _entryTags,
        );
        final created = result.valueOrNull;
        if (result.isSuccess && created != null) {
          // Keep the ID after a failed flush so retrying updates this entry
          // instead of creating a duplicate.
          _isEditing = true;
          _entry = created;
          await provider.flush();
          saved = true;
        } else {
          failureAlreadyReported = true;
        }
      }

      if (!saved) {
        if (_disposed || !mounted) return false;
        setState(() => _isSaving = false);
        if (!failureAlreadyReported) {
          showErrorDialog(AppLocalizations.of(context).diaryEntrySaveError);
        }
        return false;
      }
      if (_disposed || !mounted) return false;
      final savedMessage = AppLocalizations.of(context).diaryEntrySaved;
      // The saved entry references every path still in _imagePaths; remove
      // only images that were imported and then deleted before this save.
      await _deleteUnreferencedNewImages();
      if (_disposed || !mounted) return true;

      setState(() {
        // Text written while the save was in flight is still unsaved: the
        // next autosave has to pick it up.
        if (_changeCounter == changesAtStart) {
          _hasChanges = false;
        }
        _isSaving = false;
      });
      if (!silent) {
        HapticHelper.light();
        showSuccessNotification(savedMessage);
      }
      return true;
    } catch (_) {
      if (_disposed) return false;
      if (!mounted) return false;
      AppLogger().error(
        'DiaryEntryScreen: save failed',
        category: LogCategory.provider,
        zone: LogZone.diary,
      );
      setState(() => _isSaving = false);
      showErrorDialog(AppLocalizations.of(context).diaryEntrySaveError);
      return false;
    }
  }

  Future<void> _attemptExit() async {
    if (!_hasChanges) {
      if (!_disposed && mounted) Navigator.pop(context);
      return;
    }
    final shouldPop = await _onWillPop();
    if (shouldPop && !_disposed && mounted) Navigator.pop(context);
  }

  Future<bool> _onWillPop() async {
    if (!_hasChanges) return true;
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final result = await showGeneralDialog<String>(
      context: context,
      pageBuilder: (ctx, anim1, anim2) => AlertDialog(
        backgroundColor: colors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          l10n.diaryUnsavedTitle,
          style: TextStyle(
            color: colors.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
        content: Text(
          l10n.diaryUnsavedMsg,
          style: TextStyle(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'keep'),
            child: Text(
              l10n.diaryKeepEditing,
              style: TextStyle(color: colors.accentText),
            ),
          ),
          TextButton(
            onPressed: () async {
              final saved = await _save(silent: true);
              if (saved && ctx.mounted) Navigator.pop(ctx, 'exit');
            },
            child: Text(
              l10n.diarySaveAndExit,
              style: TextStyle(color: colors.textPrimary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'discard'),
            child: Text(
              l10n.diaryDiscard,
              style: TextStyle(color: colors.textPrimary),
            ),
          ),
        ],
      ),
      barrierDismissible: true,
      barrierLabel: '',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 200),
    );
    if (result == 'discard' && !_isSaving) {
      await _deleteUnreferencedNewImages();
    }
    return result == 'discard' || result == 'exit';
  }

  Future<void> _deleteEntry() async {
    final l10n = AppLocalizations.of(context);
    if (_entry == null) return;
    final confirmed = await showDeleteConfirmation(context);
    if (confirmed != true || _disposed || !mounted) return;
    final diaryProv = context.read<DiaryProvider>();
    final deleted = _entry;
    if (deleted == null) return;
    final deletedSuccessfully = await diaryProv.deleteEntry(deleted.id);
    if (!deletedSuccessfully || _disposed || !mounted) return;
    showSuccessNotification(
      l10n.diaryEntryDeleted,
      actionLabel: l10n.undo,
      onAction: () => diaryProv.restoreEntry(deleted),
    );
    Navigator.pop(context);
  }

  Future<void> _pickImages() async {
    try {
      final pickedFiles = await FilePicker.pickFiles(type: FileType.image);
      // The native picker is a long async gap: the entry may be gone.
      if (_disposed || !mounted || pickedFiles.isEmpty) return;

      final storage = context.read<IStorageService>();
      final securePaths = <String>[];
      var failed = 0;
      var storageFull = false;
      for (final picked in pickedFiles) {
        try {
          final size = await picked.length();
          if (size == null || size > IStorageService.maxAttachmentBytes) {
            failed++;
            continue;
          }
          final path = picked.path;
          if (path != null) {
            securePaths.add(
              await storage.saveAttachmentFromFile(picked.name, path),
            );
            continue;
          }
          final bytes = await picked.readAsBytes();
          securePaths.add(await storage.saveAttachment(picked.name, bytes));
        } on AttachmentStorageLimitException {
          storageFull = true;
          failed++;
        } catch (error, stack) {
          AppLogger().warning(
            'Could not encrypt selected diary image',
            category: LogCategory.storage,
            error: error,
            stack: stack,
          );
          failed++;
        }
      }

      if (_disposed || !mounted) {
        for (final path in securePaths) {
          try {
            await _storage.deleteAttachment(path);
          } catch (_) {
            // Best effort; the screen is already gone.
          }
        }
        return;
      }
      if (!mounted) return;
      if (securePaths.isNotEmpty) {
        _newImagePaths.addAll(securePaths);
        setState(() {
          _imagePaths.addAll(securePaths);
          _markChanged();
        });
        _scheduleAutoSave();
      }
      if (storageFull) {
        showErrorDialog(AppLocalizations.of(context).attachmentStorageFull);
      } else if (failed > 0) {
        final l10n = AppLocalizations.of(context);
        if (securePaths.isEmpty) {
          showErrorDialog(l10n.notificationErrorFilePick);
        } else {
          showWarningDialog(
            l10n.filesUploadedSummary(securePaths.length, failed),
          );
        }
      }
    } catch (error, stack) {
      AppLogger().error(
        'Diary image selection failed',
        category: LogCategory.storage,
        error: error,
        stack: stack,
      );
      if (!_disposed && mounted) {
        showErrorDialog(AppLocalizations.of(context).notificationErrorFilePick);
      }
    }
  }

  void _showTemplatePicker() {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      size: 18,
                      color: colors.accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    l10n.diaryTemplates,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ...diaryTemplates.map((t) => _templateItem(t, l10n, ctx)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _templateItem(
    DiaryTemplate t,
    AppLocalizations l10n,
    BuildContext ctx,
  ) {
    final colors = BrainColors.of(ctx);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () {
          Navigator.pop(ctx);
          _applyTemplate(t);
        },
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border.withValues(alpha: 0.12)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(t.icon, size: 22, color: colors.accent),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _templateName(t.id, l10n),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _templateHint(t.id, l10n),
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textTertiary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colors.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _templateName(String id, AppLocalizations l10n) {
    switch (id) {
      case 'free':
        return l10n.diaryTemplateFree;
      case 'gratitude':
        return l10n.diaryTemplateGratitude;
      case 'reflection':
        return l10n.diaryTemplateReflection;
      case 'dream':
        return l10n.diaryTemplateDream;
      case 'meeting':
        return l10n.diaryTemplateMeeting;
      case 'mood':
        return l10n.diaryTemplateMood;
      case 'idea':
        return l10n.diaryTemplateIdea;
      case 'week_review':
        return l10n.diaryTemplateWeek;
      default:
        return id;
    }
  }

  String _templateHint(String id, AppLocalizations l10n) {
    switch (id) {
      case 'free':
        return l10n.diaryTemplateFreeHint;
      case 'gratitude':
        return l10n.diaryTemplateGratitudeHint;
      case 'reflection':
        return l10n.diaryTemplateReflectionHint;
      case 'dream':
        return l10n.diaryTemplateDreamHint;
      case 'meeting':
        return l10n.diaryTemplateMeetingHint;
      case 'mood':
        return l10n.diaryTemplateMoodHint;
      case 'idea':
        return l10n.diaryTemplateIdeaHint;
      case 'week_review':
        return l10n.diaryTemplateWeekHint;
      default:
        return '';
    }
  }

  void _applyTemplate(DiaryTemplate template) {
    final l10n = AppLocalizations.of(context);
    final placeholderContent = template.content(l10n);
    if (placeholderContent != null) {
      final delta = _textToDelta(placeholderContent);
      _useController(
        QuillController(
          document: Document.fromJson(delta),
          selection: const TextSelection.collapsed(offset: 0),
        ),
      );
      _updateCounts();
    }
    if (!_entryTags.contains(template.id)) {
      _entryTags = [..._entryTags, template.id];
    }
    setState(_markChanged);
  }

  List<Map<String, dynamic>> _textToDelta(String text) {
    final lines = text.split('\n');
    final delta = <Map<String, dynamic>>[];
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.startsWith('## ')) {
        delta.add({
          'insert': line.substring(3),
          'attributes': {'header': 2},
        });
      } else if (line.startsWith('- ')) {
        delta.add({'insert': line.substring(2)});
      } else if (line.startsWith('1. ') ||
          line.startsWith('2. ') ||
          line.startsWith('3. ')) {
        delta.add({'insert': line.substring(3)});
      } else {
        delta.add({'insert': line});
      }
      if (i < lines.length - 1) {
        delta.add({'insert': '\n'});
      }
    }
    // Quill requires the document to end with a newline. Template strings and
    // legacy plain text do not always carry one, and Document.fromJson asserts.
    final lastInsert = delta.isEmpty ? null : delta.last['insert'];
    if (lastInsert is! String || !lastInsert.endsWith('\n')) {
      delta.add({'insert': '\n'});
    }
    return delta;
  }

  String _formatDateTitle(DateTime date) {
    final locale = Localizations.localeOf(context).languageCode;
    return DateFormat.yMMMd(locale).format(date);
  }

  String get _readingTime {
    final wordsPerMinute = 200;
    if (_wordCount == 0) {
      return AppLocalizations.of(context).readingTimeUnderMinute;
    }
    final minutes = (_wordCount / wordsPerMinute).ceil();
    return AppLocalizations.of(context).readingTimeMinutes(minutes);
  }

  // ─── TAG SYSTEM ────────────────────────────────────────────────

  void _onTagChanged() {
    final text = _tagController.text.trim();
    if (text.isEmpty) {
      _removeTagOverlay();
      return;
    }
    final provider = context.read<DiaryProvider>();
    final suggestions = provider.allTags
        .where(
          (t) =>
              t.toLowerCase().contains(text.toLowerCase()) &&
              !_entryTags.contains(t),
        )
        .toList();
    if (suggestions.isEmpty) {
      _removeTagOverlay();
      return;
    }
    _tagSuggestions = suggestions;
    _showTagOverlay();
  }

  void _showTagOverlay() {
    final colors = BrainColors.of(context);
    _removeTagOverlay();
    _tagOverlay = OverlayEntry(
      builder: (context) => Positioned(
        width: 200,
        child: CompositedTransformFollower(
          link: _tagLayerLink,
          offset: const Offset(0, 32),
          showWhenUnlinked: false,
          child: Material(
            color: colors.card,
            elevation: 8,
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 160),
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 4),
                itemCount: _tagSuggestions.length,
                itemBuilder: (_, i) => InkWell(
                  onTap: () {
                    _addTag(_tagSuggestions[i]);
                    _tagController.clear();
                    _removeTagOverlay();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Text(
                      '#${_tagSuggestions[i]}',
                      style: TextStyle(fontSize: 13, color: colors.textPrimary),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(_tagOverlay!);
  }

  void _removeTagOverlay() {
    _tagOverlay?.remove();
    _tagOverlay = null;
  }

  void _addTag(String tag) {
    if (!_entryTags.contains(tag)) {
      setState(() {
        _entryTags.add(tag);
        _markChanged();
      });
      _scheduleAutoSave();
    }
  }

  void _removeTag(String tag) {
    setState(() {
      _entryTags.remove(tag);
      _markChanged();
    });
  }

  void _submitTag(String value) {
    final trimmed = value.trim();
    if (trimmed.isNotEmpty && !_entryTags.contains(trimmed)) {
      setState(() {
        _entryTags.add(trimmed);
        _markChanged();
      });
      _tagController.clear();
      _removeTagOverlay();
      _scheduleAutoSave();
    }
  }

  // ─── BUILD ─────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final provider = context.watch<DiaryProvider>();
    if (widget.entryId != null && _entry == null) {
      // A blank editor here would auto-save a duplicate of the entry that is
      // still arriving (or show nothing for one that is gone).
      if (!provider.isLoaded) {
        if (provider.loadFailed) {
          return LoadErrorScreen(onRetry: () => provider.loadEntries());
        }
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return Scaffold(
        backgroundColor: colors.scaffoldBackground,
        appBar: AppBar(
          leading: const BackButton(),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: const SafeArea(child: EntityGoneView()),
      );
    }
    final wordGoal = provider.wordGoal;
    final todayWords = provider.todayWordCount;

    return PopScope(
      canPop: !_hasChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _disposed) return;
        await _attemptExit();
      },
      child: Scaffold(
        backgroundColor: colors.scaffoldBackground,
        floatingActionButton: _hasChanges
            ? FloatingActionButton.extended(
                onPressed: () => _save(),
                backgroundColor: colors.accent,
                foregroundColor: colors.onAccent,
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                icon: const Icon(Icons.check_rounded, size: 20),
                label: Text(
                  l10n.save,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              )
            : null,
        appBar: AppBar(
          elevation: 0,
          backgroundColor: colors.scaffoldBackground,
          leading: IconButton(
            tooltip: l10n.goBack,
            icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
            onPressed: _attemptExit,
          ),
          title: Text(
            _isEditing ? l10n.diaryEditEntry : l10n.diaryNewEntry,
            style: TextStyle(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ),
          actions: [
            // More options menu (templates + AI placeholder)
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'templates') _showTemplatePicker();
              },
              padding: EdgeInsets.zero,
              offset: const Offset(0, 40),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              color: colors.card,
              elevation: 4,
              itemBuilder: (_) => [
                PopupMenuItem(
                  height: 36,
                  value: 'templates',
                  child: Row(
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        size: 16,
                        color: colors.accent,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        l10n.diaryTemplates,
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(
                  Icons.more_vert_rounded,
                  size: 20,
                  color: colors.textSecondary,
                ),
              ),
            ),
            if (_isEditing)
              IconButton(
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: colors.red.withValues(alpha: 0.7),
                ),
                onPressed: _deleteEntry,
                tooltip: l10n.diaryDeleteEntryTitle,
              ),
            SaveStatusBadge(
              isSaving: _isSaving,
              hasChanges: _hasChanges,
              savedLabel: l10n.diarySaved,
              unsavedLabel: l10n.diaryUnsaved,
              savingLabel: l10n.saving,
            ),
          ],
        ),
        body: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildCompactHeader(context, l10n, wordGoal, todayWords),
              _buildTitleField(context, l10n),
              Divider(height: 1, color: colors.border.withValues(alpha: 0.3)),
              SizedBox(
                height: 300,
                child: GestureDetector(
                  onTap: () => _editorFocus.requestFocus(),
                  child: QuillEditor.basic(
                    controller: _quillController,
                    focusNode: _editorFocus,
                    config: QuillEditorConfig(
                      placeholder: l10n.diaryWriteHere,
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                      autoFocus: false,
                      scrollable: true,
                    ),
                  ),
                ),
              ),
              if (_showExtraOptions) ...[
                _buildMoodRatingSelector(l10n),
                _buildTagsField(l10n),
                if (_imagePaths.isNotEmpty) _buildImageStrip(l10n),
              ],
              SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildStatusBar(l10n),
                    _buildQuickToggles(context, l10n),
                    if (_showToolbar)
                      Container(
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(
                              color: colors.border.withValues(alpha: 0.15),
                            ),
                          ),
                        ),
                        child: SizedBox(
                          height: 140,
                          child: SingleChildScrollView(
                            child: QuillSimpleToolbar(
                              controller: _quillController,
                              config: const QuillSimpleToolbarConfig(
                                multiRowsDisplay: true,
                                showBoldButton: true,
                                showItalicButton: true,
                                showUnderLineButton: true,
                                showStrikeThrough: true,
                                showColorButton: true,
                                showBackgroundColorButton: true,
                                showHeaderStyle: true,
                                showListNumbers: true,
                                showListBullets: true,
                                showListCheck: true,
                                showQuote: true,
                                showCodeBlock: true,
                                showLink: true,
                                showSubscript: true,
                                showSuperscript: true,
                                showClearFormat: true,
                                showFontFamily: true,
                                showFontSize: true,
                                showSearchButton: true,
                                showAlignmentButtons: true,
                                showUndo: true,
                                showRedo: true,
                                showDirection: false,
                                axis: Axis.horizontal,
                                toolbarSectionSpacing: 4,
                                toolbarIconCrossAlignment:
                                    WrapCrossAlignment.center,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── COMPACT HEADER (date + word goal + pin) ──────────────────

  Widget _buildCompactHeader(
    BuildContext context,
    AppLocalizations l10n,
    int wordGoal,
    int todayWords,
  ) {
    final colors = BrainColors.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      color: colors.card.withValues(alpha: 0.15),
      child: Row(
        children: [
          // Date picker
          InkWell(
            onTap: _pickDate,
            borderRadius: BorderRadius.circular(8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.calendar_today_rounded,
                  size: 13,
                  color: colors.accent,
                ),
                const SizedBox(width: 6),
                Text(
                  DateFormat.yMMMd(locale).format(_selectedDate),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
                Icon(
                  Icons.expand_more_rounded,
                  size: 14,
                  color: colors.textTertiary,
                ),
              ],
            ),
          ),
          const Spacer(),
          // Pin toggle
          Semantics(
            checked: _isPinned,
            label: AppLocalizations.of(context).pinEntry,
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _isPinned = !_isPinned;
                  _markChanged();
                });
                _scheduleAutoSave();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Icon(
                  _isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                  size: 15,
                  color: _isPinned ? colors.orange : colors.textTertiary,
                ),
              ),
            ),
          ),
          // Word goal (compact)
          if (wordGoal > 0)
            GestureDetector(
              onTap: () => _showSetWordGoalDialog(context, l10n),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: todayWords >= wordGoal
                      ? colors.green.withValues(alpha: 0.1)
                      : colors.card,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      todayWords >= wordGoal
                          ? Icons.emoji_events_rounded
                          : Icons.track_changes_rounded,
                      size: 11,
                      color: todayWords >= wordGoal
                          ? colors.green
                          : colors.textTertiary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$todayWords/$wordGoal',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: todayWords >= wordGoal
                            ? colors.readableText(colors.green)
                            : colors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _showSetWordGoalDialog(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final colors = BrainColors.of(context);
    final controller = TextEditingController(text: '0');
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => DisposeOnUnmount(
        onDispose: controller.dispose,
        child: AlertDialog(
        backgroundColor: colors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          l10n.diaryWordGoalSet,
          style: TextStyle(color: colors.textPrimary),
        ),
        content: TextField(
          selectAllOnFocus: false,
          textInputAction: TextInputAction.done,
          controller: controller,
          keyboardType: TextInputType.number,
          style: TextStyle(color: colors.textPrimary),
          decoration: InputDecoration(
            hintText: l10n.diaryWordGoalHint,
            hintStyle: TextStyle(color: colors.textTertiary),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              l10n.cancel,
              style: TextStyle(color: colors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () {
              final value = int.tryParse(controller.text);
              if (value != null && value > 0) Navigator.pop(ctx, value);
            },
            child: Text(l10n.save, style: TextStyle(color: colors.accentText)),
          ),
        ],
        ),
      ),
    );
    if (result != null && result > 0) {
      if (!context.mounted) return;
      context.read<DiaryProvider>().setWordGoal(result);
    }
  }

  // ─── QUICK TOGGLES ROW ────────────────────────────────────────

  Widget _buildQuickToggles(BuildContext context, AppLocalizations l10n) {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Row(
        children: [
          // Toggle extra options (mood, rating, tags, images)
          _toggleChip(
            icon: Icons.mood_outlined,
            label: l10n.status,
            isActive: _showExtraOptions,
            onTap: () => setState(() => _showExtraOptions = !_showExtraOptions),
          ),
          const SizedBox(width: 4),
          // Toggle toolbar
          _toggleChip(
            icon: Icons.format_bold_rounded,
            label: l10n.format,
            isActive: _showToolbar,
            onTap: () => setState(() => _showToolbar = !_showToolbar),
          ),
          const Spacer(),
          // Quick mood indicator
          if (_selectedMood != null || _selectedRating > 0)
            GestureDetector(
              onTap: () =>
                  setState(() => _showExtraOptions = !_showExtraOptions),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_selectedMood != null)
                      Text(
                        _moodEmoji(_selectedMood!),
                        style: const TextStyle(fontSize: 13),
                      ),
                    if (_selectedRating > 0)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(
                          _selectedRating,
                          (i) => const Icon(
                            Icons.star_rounded,
                            size: 12,
                            color: Colors.amber,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _toggleChip({
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    final colors = BrainColors.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isActive ? colors.accent.withValues(alpha: 0.1) : colors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive
                ? colors.accent.withValues(alpha: 0.3)
                : colors.border.withValues(alpha: 0.15),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: isActive ? colors.accentText : colors.textTertiary,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isActive ? colors.accentText : colors.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── TITLE FIELD ──────────────────────────────────────────────

  Widget _buildTitleField(BuildContext context, AppLocalizations l10n) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: TextField(
        selectAllOnFocus: false,
        textInputAction: TextInputAction.done,
        controller: _titleController,
        focusNode: _titleFocus,
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: colors.textPrimary,
          letterSpacing: -0.5,
          height: 1.3,
        ),
        decoration: InputDecoration(
          hintText: l10n.diaryTitleHint,
          hintStyle: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: colors.textTertiary,
            letterSpacing: -0.5,
          ),
          border: InputBorder.none,
          isDense: true,
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );
  }

  // ─── TAGS FIELD (con autocompletado) ──────────────────────────

  Widget _buildTagsField(AppLocalizations l10n) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_entryTags.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _entryTags
                    .map(
                      (tag) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                '#$tag',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: colors.accentText,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Semantics(
                              button: true,
                              label: AppLocalizations.of(context).delete,
                              child: GestureDetector(
                                onTap: () => _removeTag(tag),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 14,
                                  color: colors.accent.withValues(alpha: 0.5),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          CompositedTransformTarget(
            link: _tagLayerLink,
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 28,
                    child: TextField(
                      selectAllOnFocus: false,
                      textInputAction: TextInputAction.done,
                      controller: _tagController,
                      style: TextStyle(fontSize: 12, color: colors.textPrimary),
                      decoration: InputDecoration(
                        hintText: l10n.addTagHint,
                        hintStyle: TextStyle(
                          fontSize: 12,
                          color: colors.textTertiary,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 4),
                      ),
                      onSubmitted: _submitTag,
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label: AppLocalizations.of(context).addTag,
                  child: GestureDetector(
                    onTap: () => _submitTag(_tagController.text),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: colors.accent.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.add_rounded,
                        size: 16,
                        color: colors.accent,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── MOOD & RATING ────────────────────────────────────────────

  Widget _buildMoodRatingSelector(AppLocalizations l10n) {
    final colors = BrainColors.of(context);
    return GestureDetector(
      onTap: () => setState(() => _showMoodRating = !_showMoodRating),
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        padding: EdgeInsets.all(_showMoodRating ? 14 : 8),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.border.withValues(alpha: 0.15)),
        ),
        child: _showMoodRating
            ? _buildMoodRatingExpanded(l10n)
            : _buildMoodRatingCollapsed(l10n),
      ),
    );
  }

  Widget _buildMoodRatingCollapsed(AppLocalizations l10n) {
    final colors = BrainColors.of(context);
    final hasMood = _selectedMood != null;
    final hasRating = _selectedRating > 0;
    return Row(
      children: [
        Icon(Icons.mood_outlined, size: 16, color: colors.textTertiary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            hasMood || hasRating ? '' : l10n.diaryHowFeel,
            style: TextStyle(fontSize: 12, color: colors.textSecondary),
          ),
        ),
        if (hasMood)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Text(
              _moodEmoji(_selectedMood!),
              style: const TextStyle(fontSize: 18),
            ),
          ),
        if (hasRating)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(
              _selectedRating,
              (i) =>
                  const Icon(Icons.star_rounded, size: 16, color: Colors.amber),
            ),
          ),
        if (hasMood || hasRating) const SizedBox(width: 4),
        Icon(Icons.expand_more_rounded, size: 16, color: colors.textTertiary),
      ],
    );
  }

  Widget _buildMoodRatingExpanded(AppLocalizations l10n) {
    final colors = BrainColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.mood_outlined, size: 16, color: colors.textSecondary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                l10n.diaryHowFeel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
            ),
            const Spacer(),
            Semantics(
              button: true,
              label: AppLocalizations.of(context).close,
              child: GestureDetector(
                onTap: () => setState(() => _showMoodRating = false),
                child: Icon(
                  Icons.expand_less_rounded,
                  size: 18,
                  color: colors.textTertiary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: _moods
              .map(
                (m) => GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedMood = _selectedMood == m.id ? null : m.id;
                      _markChanged();
                    });
                    _scheduleAutoSave();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: _selectedMood == m.id
                          ? m.color.withValues(alpha: 0.12)
                          : colors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: _selectedMood == m.id
                            ? m.color.withValues(alpha: 0.3)
                            : colors.border.withValues(alpha: 0.15),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(m.emoji, style: const TextStyle(fontSize: 16)),
                        const SizedBox(width: 4),
                        Text(
                          m.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _selectedMood == m.id
                                ? m.color
                                : colors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 12),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            Text(
              '${l10n.diaryRating}:',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(width: 4),
            ...List.generate(5, (i) {
              final star = i + 1;
              return Semantics(
                button: true,
                label: AppLocalizations.of(context).ratingLabel,
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedRating = _selectedRating == star ? 0 : star;
                      _markChanged();
                    });
                    _scheduleAutoSave();
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(right: 2),
                    child: Icon(
                      star <= _selectedRating
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 26,
                      color: star <= _selectedRating
                          ? Colors.amber
                          : colors.textTertiary.withValues(alpha: 0.3),
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ],
    );
  }

  // ─── STATUS BAR (word count, chars, reading time) ────────────

  Widget _buildStatusBar(AppLocalizations l10n) {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: Row(
        children: [
          Icon(Icons.short_text_rounded, size: 14, color: colors.textTertiary),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              l10n.diaryWords(_wordCount),
              style: TextStyle(fontSize: 11, color: colors.textTertiary),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 3,
            height: 3,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.textTertiary.withValues(alpha: 0.4),
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.text_fields_rounded, size: 14, color: colors.textTertiary),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              l10n.diaryCharacters(_charCount),
              style: TextStyle(fontSize: 11, color: colors.textTertiary),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 3,
            height: 3,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.textTertiary.withValues(alpha: 0.4),
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.schedule_rounded, size: 14, color: colors.textTertiary),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              _readingTime,
              style: TextStyle(fontSize: 11, color: colors.textTertiary),
            ),
          ),
          const Spacer(),
          Semantics(
            button: true,
            label: AppLocalizations.of(context).diaryAddImage,
            child: GestureDetector(
              onTap: _pickImages,
              child: Icon(
                Icons.add_photo_alternate_rounded,
                size: 16,
                color: colors.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── IMAGE STRIP ──────────────────────────────────────────────

  Widget _buildImageStrip(AppLocalizations l10n) {
    final colors = BrainColors.of(context);
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _imagePaths.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (_, index) {
          if (index == _imagePaths.length) {
            return Semantics(
              button: true,
              label: AppLocalizations.of(context).diaryAddImage,
              child: GestureDetector(
                onTap: _pickImages,
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: colors.border.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Icon(Icons.add_rounded, color: colors.textTertiary),
                ),
              ),
            );
          }
          final path = _imagePaths[index];
          return Stack(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SecureAttachmentImage(path: path, fit: BoxFit.cover),
                ),
              ),
              Positioned(
                top: -3,
                right: -3,
                child: Semantics(
                  button: true,
                  label: AppLocalizations.of(context).diaryRemoveImage,
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _imagePaths.removeAt(index);
                        _markChanged();
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color: Colors.black87,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.close_rounded,
                        size: 10,
                        color: colors.red,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ─── HELPERS ──────────────────────────────────────────────────

  String _moodEmoji(String mood) {
    for (final m in _moods) {
      if (m.id == mood) return m.emoji;
    }
    return '\u{1F610}';
  }

  Future<void> _pickDate() async {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      currentDate: now,
      helpText: l10n.selectDate,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            datePickerTheme: DatePickerThemeData(
              backgroundColor: colors.card,
              headerBackgroundColor: colors.accent,
              headerForegroundColor: colors.onAccent,
              headerHelpStyle: TextStyle(
                color: colors.onAccent,
                fontSize: 14,
              ),
              todayForegroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return colors.onAccent;
                }
                return colors.accentText;
              }),
              todayBackgroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return colors.accent;
                }
                return colors.accent.withValues(alpha: 0.12);
              }),
              todayBorder: BorderSide(color: colors.accent, width: 1.5),
              dayForegroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return colors.onAccent;
                }
                return colors.textPrimary;
              }),
              dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return colors.accent;
                }
                if (states.contains(WidgetState.hovered)) {
                  return colors.accent.withValues(alpha: 0.08);
                }
                return Colors.transparent;
              }),
              dayShape: WidgetStateProperty.all(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              yearForegroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return colors.onAccent;
                }
                return colors.textPrimary;
              }),
              yearBackgroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return colors.accent;
                }
                return Colors.transparent;
              }),
              surfaceTintColor: Colors.transparent,
            ),
          ),
          child: child!,
        );
      },
    );
    if (!mounted) return;
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _markChanged();
      });
      _scheduleAutoSave();
    }
  }
}
