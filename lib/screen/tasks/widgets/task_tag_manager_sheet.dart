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
import '../../../utils/status_helpers.dart';
import '../../../widgets/dispose_on_unmount.dart';
import '../../../widgets/keyboard_aware_padding.dart';
import '../../../widgets/tag_color_picker.dart';
import '../../../widgets/load_error_screen.dart';

void showTagManagerSheet(
  BuildContext context, {
  required List<String> selectedTags,
  required ValueChanged<List<String>> onTagsChanged,
}) {
  final colors = BrainColors.of(context);
  final searchController = TextEditingController();
  final nameController = TextEditingController();
  int newTagColorValue = colors.accent.toARGB32();

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      String searchQuery = '';
      return DisposeOnUnmount(
        onDispose: () {
          searchController.dispose();
          nameController.dispose();
        },
        child: StatefulBuilder(
        builder: (mctx, setModalState) {
          return KeyboardAwarePadding(
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.75,
              ),
              padding: const EdgeInsets.all(16),
              child: Consumer<TagsProvider>(
                builder: (context, tagsProv, _) {
                  final l10n = AppLocalizations.of(context);
                  if (tagsProv.loadFailed) {
                    return LoadErrorView(
                      compact: true,
                      onRetry: () => tagsProv.loadTags(),
                    );
                  }
                  final allTags = tagsProv.tags;
                  final filtered = searchQuery.isEmpty
                      ? allTags
                      : allTags
                            .where(
                              (t) => t.name.toLowerCase().contains(
                                searchQuery.toLowerCase(),
                              ),
                            )
                            .toList();

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              AppLocalizations.of(context).tags,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.close,
                              color: colors.textSecondary,
                            ),
                            tooltip: MaterialLocalizations.of(
                              context,
                            ).closeButtonTooltip,
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        selectAllOnFocus: false,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => FocusScope.of(context).unfocus(),
                        controller: searchController,
                        onChanged: (v) => setModalState(() => searchQuery = v),
                        style: const TextStyle(fontSize: 14),
                        decoration: InputDecoration(
                          hintText: '${AppLocalizations.of(context).search}...',
                          prefixIcon: Icon(
                            Icons.search,
                            size: 20,
                            color: colors.textTertiary,
                          ),
                          suffixIcon: searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: Icon(
                                    Icons.clear,
                                    size: 18,
                                    color: colors.textSecondary,
                                  ),
                                  tooltip: AppLocalizations.of(
                                    context,
                                  ).clearSearch,
                                  onPressed: () {
                                    searchController.clear();
                                    setModalState(() => searchQuery = '');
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
                      const SizedBox(height: 8),
                      Expanded(
                        child: filtered.isEmpty
                            ? Center(
                                child: Text(
                                  searchQuery.isNotEmpty
                                      ? AppLocalizations.of(context).noResults
                                      : AppLocalizations.of(context).noTags,
                                  style: TextStyle(color: colors.textTertiary),
                                ),
                              )
                            // Builder, not a mapped list: the sheet lists
                            // every tag in the app.
                            : ListView.builder(
                                itemCount: filtered.length,
                                itemBuilder: (context, index) {
                                  final t = filtered[index];
                                  final isSelected = selectedTags.contains(
                                    t.id,
                                  );
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 4),
                                    color: isSelected
                                        ? t.color.withValues(alpha: 0.1)
                                        : colors.surface,
                                    child: ListTile(
                                      onTap: () => setModalState(() {
                                        final updated = List<String>.from(
                                          selectedTags,
                                        );
                                        if (isSelected) {
                                          updated.remove(t.id);
                                        } else {
                                          updated.add(t.id);
                                        }
                                        selectedTags = updated;
                                        onTagsChanged(updated);
                                      }),
                                      leading: Container(
                                        width: 40,
                                        height: 40,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: t.color.withValues(
                                            alpha: 0.16,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            11,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.label_rounded,
                                          size: 20,
                                          color: t.color,
                                        ),
                                      ),
                                      title: Text(
                                        t.name,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: isSelected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: colors.textPrimary,
                                        ),
                                      ),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            icon: Icon(
                                              Icons.edit,
                                              size: 18,
                                              color: colors.textSecondary,
                                            ),
                                            tooltip: AppLocalizations.of(
                                              context,
                                            ).edit,
                                            onPressed: () => _editTagInDialog(
                                              context,
                                              tagsProv,
                                              t,
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: l10n.delete,
                                            icon: Icon(
                                              Icons.delete_outline,
                                              size: 18,
                                              color: colors.red,
                                            ),
                                            onPressed: () async {
                                              final confirm =
                                                  await showDeleteConfirmation(
                                                    context,
                                                    itemName: t.name,
                                                  );
                                              if (confirm != true ||
                                                  !context.mounted) {
                                                return;
                                              }
                                              final deleted = await tagsProv
                                                  .deleteTag(t.id);
                                              if (!deleted ||
                                                  !context.mounted) {
                                                return;
                                              }
                                              setModalState(() {});
                                              showSuccessNotification(
                                                AppLocalizations.of(
                                                  context,
                                                ).tagDeleted,
                                                actionLabel:
                                                    AppLocalizations.of(
                                                      context,
                                                    ).undo,
                                                onAction: () {
                                                  unawaited(
                                                    tagsProv.restoreTag(t),
                                                  );
                                                },
                                              );
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                      const Divider(height: 12),
                      Text(
                        AppLocalizations.of(context).createNewTag,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              selectAllOnFocus: false,
                              textInputAction: TextInputAction.done,
                              controller: nameController,
                              style: const TextStyle(fontSize: 14),
                              decoration: InputDecoration(
                                hintText: AppLocalizations.of(context).tagName,
                                isDense: true,
                                filled: true,
                                fillColor: colors.card,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: colors.border),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: () async {
                              final name = nameController.text.trim();
                              if (name.isEmpty) return;
                              try {
                                await tagsProv.addTag(
                                  name: name,
                                  colorValue: newTagColorValue,
                                );
                              } catch (_) {
                                if (mctx.mounted) {
                                  showErrorDialog(
                                    AppLocalizations.of(mctx).unexpectedError,
                                  );
                                }
                                return;
                              }
                              if (!mctx.mounted) return;
                              nameController.clear();
                              setModalState(() {
                                newTagColorValue = colors.accent.toARGB32();
                              });
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: colors.green,
                              foregroundColor: BrainColors.readableOn(
                                colors.green,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              minimumSize: Size.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            // Icon-only button: name it for screen readers.
                            child: Semantics(
                              label: l10n.addTag,
                              child: const Icon(Icons.add, size: 18),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          );
        },
        ),
      );
    },
  );
}

void _editTagInDialog(BuildContext context, TagsProvider prov, Tag tag) {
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
        title: Text(
          AppLocalizations.of(dState).tagEditTitle,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                selectAllOnFocus: false,
                textInputAction: TextInputAction.done,
                controller: editNameCtrl,
                decoration: InputDecoration(
                  hintText: AppLocalizations.of(context).tagName,
                  filled: true,
                  fillColor: colors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TagColorPicker(
                selectedColorValue: editColorValue,
                onColorChanged: (v) => setDialogState(() => editColorValue = v),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dctx),
            child: Text(AppLocalizations.of(context).cancel),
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
