// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../models/note.dart';
import '../../models/tag.dart';
import '../../providers/goals_provider.dart';
import '../../providers/notes_provider.dart';
import '../../providers/projects_provider.dart';
import '../../providers/tags_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../services/interfaces/storage_service_interface.dart';
import '../../utils/byte_format.dart';
import '../../utils/format_prefs.dart';
import '../../utils/logging.dart';
import '../../utils/note_colors.dart';
import '../../utils/time_ago.dart';
import '../../utils/notification_service_v2.dart';
import '../../utils/single_item_pdf_exporter.dart';
import '../../utils/status_helpers.dart';
import '../../widgets/entity_gone_view.dart';
import '../../widgets/file_viewer.dart';
import '../../widgets/load_error_screen.dart';

class NoteDetailScreen extends StatefulWidget {
  final String? noteId;

  const NoteDetailScreen({super.key, this.noteId});

  @override
  State<NoteDetailScreen> createState() => _NoteDetailScreenState();
}

class _NoteDetailScreenState extends State<NoteDetailScreen> {
  Note? _note;

  @override
  void initState() {
    super.initState();
    if (widget.noteId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final note = context.read<NotesProvider>().getNoteById(widget.noteId!);
        // A missing note is handled in build (gone state); popping here would
        // also close the screen for a note whose provider is still loading.
        if (note != null) setState(() => _note = note);
      });
    }
  }

  /// The displayed note: the cached copy, falling back to a fresh provider
  /// lookup (which also covers notes that arrived after this screen opened).
  Note? _currentNote(NotesProvider provider) {
    if (_note != null) return _note;
    final id = widget.noteId;
    if (id == null) return null;
    return provider.getNoteById(id);
  }

  void _refreshNote() {
    if (widget.noteId != null && mounted) {
      final note = context.read<NotesProvider>().getNoteById(widget.noteId!);
      if (note != null) setState(() => _note = note);
    }
  }

  Future<void> _toggleFavorite() async {
    final note = _currentNote(context.read<NotesProvider>());
    if (note == null) return;
    await context.read<NotesProvider>().toggleFavorite(note.id);
    _refreshNote();
  }

  Future<void> _togglePin() async {
    final note = _currentNote(context.read<NotesProvider>());
    if (note == null) return;
    await context.read<NotesProvider>().togglePin(note.id);
    _refreshNote();
  }

  void _openEditor() {
    final note = _currentNote(context.read<NotesProvider>());
    if (note == null) return;
    Navigator.pushNamed(
      context,
      '/note',
      arguments: note.id,
    ).then((_) => _refreshNote());
  }

  void _shareNote() {
    final note = _currentNote(context.read<NotesProvider>());
    if (note == null) return;
    final text = '${note.title}\n\n${note.content}';
    Clipboard.setData(ClipboardData(text: text));
    showSuccessNotification(
      AppLocalizations.of(context).contentCopiedForSharing,
    );
  }

  void _copyContent() {
    final note = _currentNote(context.read<NotesProvider>());
    if (note == null) return;
    final text = '${note.title}\n\n${note.content}';
    Clipboard.setData(ClipboardData(text: text));
    showSuccessNotification(
      AppLocalizations.of(context).contentCopiedToClipboard,
    );
  }

  Future<void> _duplicateNote() async {
    final note = _currentNote(context.read<NotesProvider>());
    if (note == null) return;
    final projects = context.read<ProjectsProvider>();
    final result = await context.read<NotesProvider>().duplicateNote(note.id);
    // The provider shows its own error; only claim success when there is one.
    if (!result.isSuccess) return;
    final copy = result.unwrap();
    if (copy.projectId != null) {
      await projects.syncItemLink(projectId: copy.projectId!, noteId: copy.id);
    }
    if (mounted) {
      showSuccessNotification(AppLocalizations.of(context).noteDuplicated);
    }
  }

  Future<void> _deleteNote() async {
    final note = _currentNote(context.read<NotesProvider>());
    if (note == null) return;
    final confirmed = await showDeleteConfirmation(
      context,
      itemName: note.title,
    );
    if (!confirmed || !mounted) return;
    final noteId = note.id;
    context
        .read<NotesProvider>()
        .deleteNote(noteId)
        .then((deleted) {
          if (deleted && mounted) {
            showSuccessNotification(
              AppLocalizations.of(context).noteDeleted,
              actionLabel: AppLocalizations.of(context).undo,
              onAction: () => context.read<NotesProvider>().restoreNote(noteId),
            );
            Navigator.pop(context);
          }
        })
        .catchError((_) {});
  }

  void _showMoveDialog() {
    final provider = context.read<NotesProvider>();
    final notebooks = provider.notebooks;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        final colors = BrainColors.of(ctx);
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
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
                Text(
                  AppLocalizations.of(context).moveToNotebook,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                ...notebooks.map(
                  (nb) => ListTile(
                    leading: Icon(
                      Icons.folder_outlined,
                      color: colors.textSecondary,
                    ),
                    title: Text(
                      nb,
                      style: TextStyle(color: colors.textPrimary),
                    ),
                    onTap: () async {
                      Navigator.pop(ctx);
                      final note = _currentNote(provider);
                      if (note == null) return;
                      await provider.updateNote(note.copyWith(notebook: nb));
                      _refreshNote();
                      if (mounted) {
                        showSuccessNotification(
                          AppLocalizations.of(context).noteMovedToNotebook(nb),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final notesProv = context.watch<NotesProvider>();
    final note = _currentNote(notesProv);
    if (note == null) {
      // Lookups are synchronous: once loaded, null means the note is gone,
      // not that it is still arriving.
      if (!notesProv.isLoaded) {
        if (notesProv.loadFailed) {
          return LoadErrorScreen(onRetry: () => notesProv.loadNotes());
        }
        return Scaffold(
          appBar: AppBar(title: Text(AppLocalizations.of(context).note)),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      return Scaffold(
        backgroundColor: colors.scaffoldBackground,
        appBar: AppBar(
          title: Text(AppLocalizations.of(context).note),
          leading: const BackButton(),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: const SafeArea(child: EntityGoneView()),
      );
    }

    final noteColor = notePaperColor(note);
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.note),
        actions: [
          IconButton(
            icon: Icon(
              note.isFavorite ? Icons.favorite : Icons.favorite_outline,
              color: note.isFavorite ? colors.pink : null,
            ),
            onPressed: _toggleFavorite,
            tooltip: note.isFavorite
                ? l10n.removeFromFavorites
                : l10n.addToFavorites,
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: _openEditor,
            tooltip: l10n.editNote,
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              switch (value) {
                case 'pin':
                  unawaited(_togglePin());
                  break;
                case 'share':
                  _shareNote();
                  break;
                case 'share_pdf':
                  SingleItemPdfExporter.shareNotePdf(note);
                  break;
                case 'copy':
                  _copyContent();
                  break;
                case 'duplicate':
                  unawaited(_duplicateNote());
                  break;
                case 'move':
                  _showMoveDialog();
                  break;
                case 'delete':
                  unawaited(_deleteNote());
                  break;
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'pin',
                child: Row(
                  children: [
                    Icon(
                      note.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                      size: 18,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(width: 10),
                    Text(note.isPinned ? l10n.unpin : l10n.pin),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'share',
                child: Row(
                  children: [
                    Icon(
                      Icons.share_outlined,
                      size: 18,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(width: 10),
                    Text(l10n.share),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'share_pdf',
                child: Row(
                  children: [
                    Icon(
                      Icons.picture_as_pdf_outlined,
                      size: 18,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(width: 10),
                    Text(l10n.sharePdf),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'copy',
                child: Row(
                  children: [
                    Icon(
                      Icons.copy_outlined,
                      size: 18,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(width: 10),
                    Text(l10n.copyContent),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'duplicate',
                child: Row(
                  children: [
                    Icon(
                      Icons.copy_all_outlined,
                      size: 18,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(width: 10),
                    Text(l10n.duplicate),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'move',
                child: Row(
                  children: [
                    Icon(
                      Icons.drive_file_move_outlined,
                      size: 18,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(width: 10),
                    Text(l10n.moveToNotebook),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline, size: 18, color: colors.red),
                    const SizedBox(width: 10),
                    Text(
                      l10n.delete,
                      style: TextStyle(color: colors.textPrimary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(note, noteColor),
              const SizedBox(height: 24),
              _buildMetadata(note, noteColor),
              const SizedBox(height: 20),
              if (note.content.isNotEmpty) ...[
                _buildSectionTitle(l10n.content),
                const SizedBox(height: 8),
                _buildContentCard(note.content),
                const SizedBox(height: 24),
              ],
              if (note.attachments.isNotEmpty) ...[
                _buildSectionTitle(l10n.attachments),
                const SizedBox(height: 8),
                _buildAttachments(note.attachments),
                const SizedBox(height: 24),
              ],
              // Relationships can be stored on either side. Always let the
              // panel inspect reverse links as well, otherwise converting an
              // Inbox note into a task or project hides the connection here.
              _buildLinkedItems(note),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(Note note, Color noteColor) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(BrainRadius.scale(22)),
        border: Border.all(color: noteColor.withValues(alpha: 0.22)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(noteColor.withValues(alpha: 0.16), colors.card),
            colors.card,
          ],
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              color: noteColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: noteColor.withValues(alpha: 0.28),
              ),
            ),
            child: Center(
              child: Text(note.emoji, style: const TextStyle(fontSize: 32)),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            note.title.isNotEmpty ? note.title : l10n.untitled,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              height: 1.2,
              color: colors.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              _StatusChip(
                icon: note.isFavorite ? Icons.favorite : Icons.favorite_outline,
                label: note.isFavorite ? l10n.favorite : l10n.addToFavorites,
                color: note.isFavorite ? colors.pink : colors.textSecondary,
                onTap: _toggleFavorite,
              ),
              _StatusChip(
                icon: note.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                label: note.isPinned ? l10n.pinnedNotes : l10n.pin,
                color: note.isPinned ? colors.orange : colors.textSecondary,
                onTap: _togglePin,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetadata(Note note, Color noteColor) {
    final colors = BrainColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border.withValues(alpha: 0.8)),
      ),
      child: Column(
        children: [
          _MetaRow(
            icon: Icons.folder_outlined,
            iconColor: colors.textTertiary,
            label: AppLocalizations.of(context).notebook,
            value: note.notebook,
          ),
          const SizedBox(height: 10),
          _MetaRow(
            icon: Icons.access_time,
            iconColor: colors.textTertiary,
            label: AppLocalizations.of(context).itemUpdated,
            value: timeAgo(note.updatedAt),
          ),
          const SizedBox(height: 10),
          _MetaRow(
            icon: Icons.calendar_today_outlined,
            iconColor: colors.textTertiary,
            label: AppLocalizations.of(context).itemCreated,
            value: DateFormat(
              FormatPrefs.longDateTime(padded: false),
              AppLocalizations.of(context).localeName,
            ).format(note.createdAt),
          ),
          if (note.tags.isNotEmpty) ...[
            const SizedBox(height: 12),
            Divider(height: 1, color: colors.border),
            const SizedBox(height: 12),
            _buildTags(note.tags),
          ],
        ],
      ),
    );
  }

  Widget _buildTags(List<String> tagIds) {
    return Consumer<TagsProvider>(
      builder: (context, tp, _) {
        final colors = BrainColors.of(context);
        final tags = tagIds
            .map((id) => tp.getById(id))
            .whereType<Tag>()
            .toList();
        if (tags.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context).tags,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: colors.textTertiary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: tags
                  .map(
                    (tag) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: tag.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: tag.color.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: tag.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            tag.name,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: tag.color,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSectionTitle(String title) {
    final colors = BrainColors.of(context);
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: colors.textTertiary,
            letterSpacing: 0.3,
          ),
        ),
        const Expanded(child: SizedBox()),
        Container(height: 1, width: 60, color: colors.border),
      ],
    );
  }

  Widget _buildContentCard(String content) {
    final colors = BrainColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border.withValues(alpha: 0.8)),
      ),
      child: SelectableText(
        content,
        style: TextStyle(
          fontSize: 14.5,
          height: 1.65,
          color: colors.textPrimary,
        ),
      ),
    );
  }

  Future<void> _openAttachment(NoteAttachment attachment) async {
    try {
      final storage = context.read<IStorageService>();
      if (!mounted) return;
      await FileViewer.showSecure(
        context,
        storage,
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

  Widget _buildAttachments(List<NoteAttachment> attachments) {
    final colors = BrainColors.of(context);
    return Column(
      children: attachments
          .map(
            (att) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.border),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _openAttachment(att),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: colors.cyan.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.attach_file,
                        size: 18,
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            att.fileName,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (att.size > 0)
                            Text(
                              formatBytes(att.size),
                              style: TextStyle(
                                fontSize: 11,
                                color: colors.textTertiary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.open_in_new,
                      size: 16,
                      color: colors.textTertiary,
                    ),
                  ],
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildLinkedItems(Note note) {
    return Consumer4<
      NotesProvider,
      TasksProvider,
      ProjectsProvider,
      GoalsProvider
    >(
      builder:
          (
            context,
            notesProvider,
            tasksProvider,
            projectsProvider,
            goalsProvider,
            _,
          ) {
            final l10n = AppLocalizations.of(context);
            final colors = BrainColors.of(context);
            final linkedNotes = note.linkedNoteIds
                .map((id) => notesProvider.getNoteById(id))
                .whereType<Note>()
                .toList();
            final linkedTasks = tasksProvider.tasks
                .where(
                  (task) =>
                      note.linkedTaskIds.contains(task.id) ||
                      task.linkedNoteIds.contains(note.id),
                )
                .toList();
            final linkedProjects = projectsProvider.projects
                .where(
                  (project) =>
                      project.id == note.projectId ||
                      project.noteIds.contains(note.id),
                )
                .toList();
            final linkedGoals = goalsProvider.goals
                .where((goal) => note.linkedGoalIds.contains(goal.id))
                .toList();

            if (linkedNotes.isEmpty &&
                linkedTasks.isEmpty &&
                linkedProjects.isEmpty &&
                linkedGoals.isEmpty) {
              return const SizedBox.shrink();
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionTitle(l10n.linked),
                const SizedBox(height: 8),
                if (linkedTasks.isNotEmpty)
                  _LinkedSection(
                    icon: Icons.check_circle_outline,
                    title: l10n.linkedTasks,
                    count: linkedTasks.length,
                    items: linkedTasks
                        .map(
                          (task) => _LinkedItem(
                            emoji: '✅',
                            title: task.title,
                            subtitle: l10n.task,
                            color: colors.accent,
                            onTap: () => Navigator.pushNamed(
                              context,
                              '/task',
                              arguments: task.id,
                            ),
                          ),
                        )
                        .toList(),
                  ),
                if (linkedProjects.isNotEmpty) ...[
                  if (linkedTasks.isNotEmpty) const SizedBox(height: 8),
                  _LinkedSection(
                    icon: Icons.folder_outlined,
                    title: l10n.linkedProjects,
                    count: linkedProjects.length,
                    items: linkedProjects
                        .map(
                          (project) => _LinkedItem(
                            emoji: project.emoji,
                            title: project.title,
                            subtitle: l10n.project,
                            color: Color(project.colorValue),
                            onTap: () => Navigator.pushNamed(
                              context,
                              '/project',
                              arguments: project.id,
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
                if (linkedGoals.isNotEmpty) ...[
                  if (linkedTasks.isNotEmpty || linkedProjects.isNotEmpty)
                    const SizedBox(height: 8),
                  _LinkedSection(
                    icon: Icons.track_changes_outlined,
                    title: l10n.linkedGoals,
                    count: linkedGoals.length,
                    items: linkedGoals
                        .map(
                          (goal) => _LinkedItem(
                            emoji: '🎯',
                            title: goal.title,
                            subtitle: l10n.goal,
                            color: Color(goal.colorValue),
                            onTap: () => Navigator.pushNamed(
                              context,
                              '/goal',
                              arguments: goal.id,
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
                if (linkedNotes.isNotEmpty) ...[
                  if (linkedTasks.isNotEmpty ||
                      linkedProjects.isNotEmpty ||
                      linkedGoals.isNotEmpty)
                    const SizedBox(height: 8),
                  _LinkedSection(
                    icon: Icons.sticky_note_2_outlined,
                    title: l10n.linkedNotes,
                    count: linkedNotes.length,
                    items: linkedNotes
                        .map(
                          (linkedNote) => _LinkedItem(
                            emoji: linkedNote.emoji,
                            title: linkedNote.title.isNotEmpty
                                ? linkedNote.title
                                : l10n.untitled,
                            subtitle: linkedNote.notebook,
                            color: Color(linkedNote.colorValue),
                            onTap: () {
                              Navigator.pushNamed(
                                context,
                                '/note-detail',
                                arguments: linkedNote.id,
                              ).then((_) => _refreshNote());
                            },
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
            );
          },
    );
  }
}

class _StatusChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _StatusChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: colors.readableText(color)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.readableText(color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  const _MetaRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 15, color: iconColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: TextStyle(fontSize: 12.5, color: colors.textSecondary),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 5,
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}

class _LinkedSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final int count;
  final List<Widget> items;

  const _LinkedSection({
    required this.icon,
    required this.title,
    required this.count,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: colors.textSecondary),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: colors.textTertiary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...items,
        ],
      ),
    );
  }
}

class _LinkedItem extends StatelessWidget {
  final String emoji;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _LinkedItem({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Center(
                  child: Text(emoji, style: const TextStyle(fontSize: 20)),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: colors.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
