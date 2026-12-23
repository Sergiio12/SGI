// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../config/design/app_colors.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/tag.dart';
import '../../../providers/tags_provider.dart';
import '../../../utils/notification_service_v2.dart';
import '../../dispose_on_unmount.dart';
import '../../tag_color_picker.dart';

Future<Set<String>> showTagManagerPickerModal(
  BuildContext context,
  Set<String> currentTagIds, {
  TagType type = TagType.note,
}) {
  final colors = BrainColors.of(context);
  return showModalBottomSheet<Set<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) =>
        _TagManagerPickerBody(currentTagIds: currentTagIds, type: type),
  ).then((v) => v ?? currentTagIds);
}

class _TagManagerPickerBody extends StatefulWidget {
  final Set<String> currentTagIds;
  final TagType type;

  const _TagManagerPickerBody({
    required this.currentTagIds,
    required this.type,
  });

  @override
  State<_TagManagerPickerBody> createState() => _TagManagerPickerBodyState();
}

class _TagManagerPickerBodyState extends State<_TagManagerPickerBody> {
  late Set<String> _selectedIds;
  final _searchController = TextEditingController();
  String _searchQuery = '';
  final _nameController = TextEditingController();
  int _newTagColorValue = 0xFF9D4EDD;

  @override
  void initState() {
    super.initState();
    _selectedIds = Set.from(widget.currentTagIds);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      l10n.tags,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.close,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context, _selectedIds),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                selectAllOnFocus: false,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => FocusScope.of(context).unfocus(),
                controller: _searchController,
                onChanged: (v) => setState(() => _searchQuery = v),
                style: const TextStyle(fontSize: 14),
                decoration: InputDecoration(
                  hintText: '${l10n.search}...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          tooltip: l10n.clear,
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  isDense: true,
                  filled: true,
                  fillColor: colors.card,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: colors.border),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Consumer<TagsProvider>(
                  builder: (context, tagsProv, _) {
                    final allTags = tagsProv.tags
                        .where(
                          (tag) =>
                              tag.type == widget.type ||
                              widget.currentTagIds.contains(tag.id),
                        )
                        .toList();
                    final filtered = _searchQuery.isEmpty
                        ? allTags
                        : allTags
                              .where(
                                (t) => t.name.toLowerCase().contains(
                                  _searchQuery.toLowerCase(),
                                ),
                              )
                              .toList();

                    if (allTags.isEmpty) {
                      return Center(
                        child: Text(
                          AppLocalizations.of(context).tagEmptyHint,
                          style: TextStyle(color: colors.textTertiary),
                        ),
                      );
                    }

                    if (filtered.isEmpty && _searchQuery.isNotEmpty) {
                      return Center(
                        child: Text(
                          l10n.noResults,
                          style: TextStyle(color: colors.textTertiary),
                        ),
                      );
                    }

                    return ListView(
                      children: filtered.map((t) {
                        final isSelected = _selectedIds.contains(t.id);
                        return Card(
                          margin: const EdgeInsets.only(bottom: 6),
                          color: isSelected
                              ? t.color.withValues(alpha: 0.1)
                              : colors.surface,
                          child: ListTile(
                            leading: Container(
                              width: 40,
                              height: 40,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: t.color.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Icon(
                                Icons.label_rounded,
                                size: 20,
                                color: colors.readableText(t.color),
                              ),
                            ),
                            title: Text(
                              t.name,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: colors.textPrimary,
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: l10n.edit,
                                  icon: const Icon(Icons.edit, size: 18),
                                  onPressed: () =>
                                      _editTag(context, tagsProv, t),
                                ),
                                IconButton(
                                  tooltip: l10n.delete,
                                  icon: Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                    color: colors.red,
                                  ),
                                  onPressed: () async {
                                    final deleted = await tagsProv.deleteTag(
                                      t.id,
                                    );
                                    if (!deleted || !context.mounted) return;
                                    _selectedIds.remove(t.id);
                                    setState(() {});
                                    showSuccessNotification(
                                      AppLocalizations.of(context).tagDeleted,
                                      actionLabel: AppLocalizations.of(
                                        context,
                                      ).undo,
                                      onAction: () {
                                        unawaited(tagsProv.restoreTag(t));
                                      },
                                    );
                                  },
                                ),
                                const SizedBox(width: 4),
                                isSelected
                                    ? Icon(
                                        Icons.check_circle,
                                        color: colors.readableText(t.color),
                                        size: 22,
                                      )
                                    : Icon(
                                        Icons.circle_outlined,
                                        color: colors.textTertiary,
                                        size: 22,
                                      ),
                              ],
                            ),
                            onTap: () {
                              setState(() {
                                if (isSelected) {
                                  _selectedIds.remove(t.id);
                                } else {
                                  _selectedIds.add(t.id);
                                }
                              });
                            },
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ),
              const Divider(height: 16),
              Text(
                AppLocalizations.of(context).createNewTag,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      selectAllOnFocus: false,
                      textInputAction: TextInputAction.done,
                      controller: _nameController,
                      style: const TextStyle(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: l10n.tagName,
                        isDense: true,
                        filled: true,
                        fillColor: colors.card,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: colors.border),
                        ),
                      ),
                      onSubmitted: (_) => _createTag(context),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    button: true,
                    label: l10n.tagColor,
                    child: GestureDetector(
                      onTap: () => _showColorPicker(context),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Color(_newTagColorValue),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: colors.border),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    button: true,
                    label: AppLocalizations.of(context).addTag,
                    child: FilledButton(
                      onPressed: () => _createTag(context),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.green,
                        foregroundColor: BrainColors.readableOn(colors.green),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                      child: const Icon(Icons.add, size: 20),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _createTag(BuildContext context) async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    final tagsProv = context.read<TagsProvider>();
    final l10n = AppLocalizations.of(context);
    try {
      final tag = await tagsProv.addTag(
        name: name,
        colorValue: _newTagColorValue,
        type: widget.type,
      );
      if (!mounted) return;
      _nameController.clear();
      setState(() {
        _selectedIds.add(tag.id);
        _newTagColorValue = 0xFF9D4EDD;
      });
    } catch (_) {
      if (!mounted) return;
      showErrorDialog(l10n.unexpectedError);
    }
  }

  void _showColorPicker(BuildContext context) {
    final colors = BrainColors.of(context);
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      backgroundColor: colors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              20 + MediaQuery.of(ctx).viewInsets.bottom,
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
                  AppLocalizations.of(context).tagColor,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 16),
                TagColorPicker(
                  selectedColorValue: _newTagColorValue,
                  onColorChanged: (v) {
                    setState(() => _newTagColorValue = v);
                    Navigator.pop(ctx);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _editTag(BuildContext context, TagsProvider prov, Tag tag) {
    final colors = BrainColors.of(context);
    int editColorValue = tag.color.toARGB32();
    final editNameCtrl = TextEditingController(text: tag.name);
    showDialog(
      context: context,
      builder: (dctx) => DisposeOnUnmount(
        onDispose: editNameCtrl.dispose,
        child: StatefulBuilder(
        builder: (dState, setDialogState) => AlertDialog(
          backgroundColor: colors.card,
          title: Text(AppLocalizations.of(dState).tagEditTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  selectAllOnFocus: false,
                  textInputAction: TextInputAction.done,
                  controller: editNameCtrl,
                  decoration: InputDecoration(
                    hintText: AppLocalizations.of(dState).tagName,
                  ),
                ),
                const SizedBox(height: 16),
                TagColorPicker(
                  selectedColorValue: editColorValue,
                  onColorChanged: (v) =>
                      setDialogState(() => editColorValue = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dctx),
              child: Text(AppLocalizations.of(dState).cancel),
            ),
            FilledButton(
              onPressed: () async {
                final navigator = Navigator.of(dctx);
                final l10n = AppLocalizations.of(dState);
                try {
                  await prov.updateTag(
                    tag.copyWith(
                      name: editNameCtrl.text.trim(),
                      color: Color(editColorValue),
                    ),
                  );
                } catch (_) {
                  showErrorDialog(l10n.unexpectedError);
                  return;
                }
                navigator.pop();
              },
              child: Text(AppLocalizations.of(dState).save),
            ),
          ],
        ),
        ),
      ),
    );
  }
}
