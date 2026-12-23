// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:provider/provider.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../models/note.dart';
import '../models/tag.dart';
import '../providers/tags_provider.dart';
import '../utils/haptic_helper.dart';
import '../utils/note_colors.dart';
import '../utils/time_ago.dart';

/// Text colours used on the pastel note papers. They stay dark in both themes
/// because the card surface itself is always a light sticky note.
const Color _noteInk = Color(0xFF202124);
const Color _noteInkSecondary = Color(0xFF3F444A);
const Color _noteInkTertiary = Color(0xFF5F6368);

class NoteCard extends StatelessWidget {
  final Note note;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onDelete;
  final VoidCallback? onTogglePin;
  final VoidCallback? onCopyContent;
  final VoidCallback? onShare;
  final VoidCallback? onDuplicate;
  final VoidCallback? onEdit;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onSharePdf;
  final VoidCallback? onMoveToNotebook;
  final VoidCallback? onChangeColor;
  final void Function(String tagId)? onTagTap;
  final String? searchQuery;
  final bool isSelected;
  final ValueChanged<bool>? onSelect;

  /// Masonry cards can show more body text; the list keeps a shorter preview.
  final bool grid;

  const NoteCard({
    super.key,
    required this.note,
    this.onTap,
    this.onLongPress,
    this.onDelete,
    this.onTogglePin,
    this.onCopyContent,
    this.onShare,
    this.onDuplicate,
    this.onEdit,
    this.onToggleFavorite,
    this.onSharePdf,
    this.onMoveToNotebook,
    this.onChangeColor,
    this.onTagTap,
    this.searchQuery,
    this.isSelected = false,
    this.onSelect,
    this.grid = false,
  });

  @override
  Widget build(BuildContext context) {
    final inSelectionMode = onSelect != null;
    final colors = BrainColors.of(context);
    final paper = notePaperColor(note);
    final radius = BorderRadius.circular(13);

    Widget card = Container(
      margin: EdgeInsets.only(bottom: grid ? 10 : 12),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: radius,
        border: Border.all(
          color: isSelected
              ? colors.accent
              : Colors.black.withValues(alpha: 0.07),
          width: isSelected ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: Semantics(
          button: true,
          label: note.title.isEmpty ? note.content : note.title,
          child: InkWell(
            borderRadius: radius,
            onTap: inSelectionMode ? () => onSelect!(!isSelected) : onTap,
            onLongPress: () {
              HapticHelper.medium();
              onLongPress?.call();
            },
            child: Stack(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    grid ? 12 : 15,
                    grid ? 11 : 14,
                    grid ? 12 : 15,
                    10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (note.title.isNotEmpty || note.content.isEmpty)
                        _highlightedText(
                          note.title.isNotEmpty
                              ? note.title
                              : AppLocalizations.of(context).untitled,
                          grid ? 15 : 16,
                          _noteInk,
                          fontWeight: FontWeight.w700,
                          maxLines: grid ? 3 : 2,
                        ),
                      if (note.content.isNotEmpty) ...[
                        if (note.title.isNotEmpty) const SizedBox(height: 6),
                        _highlightedText(
                          note.content,
                          grid ? 12.5 : 13,
                          _noteInkSecondary,
                          maxLines: grid ? 8 : 3,
                        ),
                      ],
                      const SizedBox(height: 9),
                      _buildFooter(context),
                    ],
                  ),
                ),
                if (isSelected)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      width: 21,
                      height: 21,
                      decoration: BoxDecoration(
                        color: colors.accent,
                        shape: BoxShape.circle,
                        border: Border.all(color: paper, width: 2),
                      ),
                      child: Icon(
                        Icons.check,
                        size: 12,
                        color: colors.onAccent,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    if (onDelete != null && !inSelectionMode) {
      card = Slidable(
        key: ValueKey('note_${note.id}'),
        endActionPane: ActionPane(
          motion: const StretchMotion(),
          extentRatio: 0.25,
          children: [
            SlidableAction(
              onPressed: (_) {
                HapticHelper.heavy();
                onDelete?.call();
              },
              backgroundColor: colors.red,
              foregroundColor: BrainColors.readableOn(colors.red),
              icon: Icons.delete_outline,
              label: AppLocalizations.of(context).delete,
              borderRadius: BorderRadius.circular(13),
            ),
          ],
        ),
        child: card,
      );
    }

    if (!inSelectionMode) {
      card = card
          .animate()
          .fadeIn(duration: 300.ms)
          .slideY(begin: 0.06, end: 0, curve: Curves.easeOut);
    }

    return card;
  }

  Widget _highlightedText(
    String text,
    double fontSize,
    Color color, {
    FontWeight? fontWeight,
    int? maxLines,
  }) {
    if (searchQuery == null ||
        searchQuery!.isEmpty ||
        !text.toLowerCase().contains(searchQuery!)) {
      return Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: fontSize,
          height: 1.32,
          color: color,
          fontWeight: fontWeight,
        ),
      );
    }
    final query = searchQuery!;
    final lower = text.toLowerCase();
    final queryLower = query.toLowerCase();
    final spans = <TextSpan>[];
    int start = 0;
    int index;
    while ((index = lower.indexOf(queryLower, start)) != -1) {
      if (index > start) {
        spans.add(TextSpan(text: text.substring(start, index)));
      }
      spans.add(
        TextSpan(
          text: text.substring(index, index + query.length),
          style: TextStyle(
            backgroundColor: Colors.amber.withValues(alpha: 0.45),
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
      start = index + query.length;
    }
    if (start < text.length) {
      spans.add(TextSpan(text: text.substring(start)));
    }
    return RichText(
      maxLines: maxLines ?? 1,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: TextStyle(
          fontSize: fontSize,
          height: 1.32,
          color: color,
          fontWeight: fontWeight,
        ),
        children: spans,
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    final tp = context.watch<TagsProvider>();
    final tags = note.tags
        .map((id) => tp.getById(id))
        .whereType<Tag>()
        .take(2)
        .toList();
    final remaining = note.tags.length - tags.length;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Wrap(
            spacing: 8,
            runSpacing: 3,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (note.emoji.isNotEmpty)
                Text(note.emoji, style: const TextStyle(fontSize: 11)),
              if (note.notebook.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.folder_outlined,
                      size: 10,
                      color: _noteInkTertiary,
                    ),
                    const SizedBox(width: 2),
                    Flexible(
                      child: Text(
                        note.notebook,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: _noteInkTertiary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              for (final tag in tags)
                GestureDetector(
                  onTap: onTagTap == null ? null : () => onTagTap!(tag.id),
                  child: Text(
                    '#${tag.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: _noteInkTertiary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              if (remaining > 0)
                Text(
                  '+$remaining',
                  style: const TextStyle(fontSize: 10, color: _noteInkTertiary),
                ),
              if (note.attachments.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.attach_file,
                      size: 10,
                      color: _noteInkTertiary,
                    ),
                    const SizedBox(width: 1),
                    Text(
                      '${note.attachments.length}',
                      style: const TextStyle(
                        fontSize: 10,
                        color: _noteInkTertiary,
                      ),
                    ),
                  ],
                ),
              Text(
                timeAgo(note.updatedAt),
                style: const TextStyle(fontSize: 10, color: _noteInkTertiary),
              ),
              if (note.isPinned)
                const Icon(Icons.push_pin, size: 12, color: _noteInkTertiary),
              if (note.isFavorite)
                const Icon(Icons.favorite, size: 12, color: Color(0xFFD93025)),
            ],
          ),
        ),
        if (onChangeColor != null)
          Semantics(
            button: true,
            label: AppLocalizations.of(context).noteColor,
            child: GestureDetector(
              onTap: onChangeColor,
              behavior: HitTestBehavior.opaque,
              child: const SizedBox(
                width: 26,
                height: 24,
                child: Icon(
                  Icons.palette_outlined,
                  size: 14,
                  color: _noteInkTertiary,
                ),
              ),
            ),
          ),
      ],
    );
  }


}
