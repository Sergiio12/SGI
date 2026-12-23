// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';

import '../config/design/app_colors.dart';
import '../models/notebook_info.dart';
import '../providers/notes_provider.dart';
import '../utils/notification_service_v2.dart';
import 'color_spectrum_picker.dart';

Future<String?> showNotebookPickerModal(
  BuildContext context, {
  String? selectedNotebook,
  bool allowAll = false,
}) {
  final provider = context.read<NotesProvider>();
  final notebooks = List<String>.from(provider.notebooks);
  return showModalBottomSheet<String?>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: BrainColors.of(context).surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _NotebookPickerSheet(
      provider: provider,
      notebooks: notebooks,
      selectedNotebook: selectedNotebook,
      allowAll: allowAll,
    ),
  );
}

class _NotebookPickerSheet extends StatefulWidget {
  final NotesProvider provider;
  final List<String> notebooks;
  final String? selectedNotebook;
  final bool allowAll;

  const _NotebookPickerSheet({
    required this.provider,
    required this.notebooks,
    required this.selectedNotebook,
    required this.allowAll,
  });

  @override
  State<_NotebookPickerSheet> createState() => _NotebookPickerSheetState();
}

class _NotebookPickerSheetState extends State<_NotebookPickerSheet> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final query = _searchController.text.toLowerCase();
    final filtered = query.isEmpty
        ? widget.notebooks
        : widget.notebooks
              .where((nb) => nb.toLowerCase().contains(query))
              .toList();

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.selectNotebook,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.close,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                selectAllOnFocus: false,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => FocusScope.of(context).unfocus(),
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: l10n.searchNotebook,
                  prefixIcon: Icon(
                    Icons.search,
                    size: 20,
                    color: colors.textTertiary,
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          tooltip: l10n.clear,
                          icon: Icon(
                            Icons.clear,
                            size: 18,
                            color: colors.textSecondary,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        )
                      : null,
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
              const SizedBox(height: 8),
              Flexible(
                child: filtered.isEmpty && query.isNotEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: Text(
                            l10n.noResults,
                            style: TextStyle(
                              color: colors.textTertiary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      )
                    : ListView(
                        shrinkWrap: true,
                        children: [
                          if (widget.allowAll)
                            _NotebookTile(
                              label: l10n.allNotebooks,
                              icon: Icons.folder,
                              iconColor: colors.blue,
                              isSelected: widget.selectedNotebook == null,
                              onTap: () => Navigator.pop(context, null),
                            ),
                          ...filtered.map((nb) {
                            final color = widget.provider.getNotebookColor(nb);
                            return _NotebookTile(
                              label: nb,
                              color: color,
                              isSelected: widget.selectedNotebook == nb,
                              onTap: () => Navigator.pop(context, nb),
                            );
                          }),
                        ],
                      ),
              ),
              const SizedBox(height: 8),
              SafeArea(
                top: false,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final navigator = Navigator.of(context);
                    final newName = await showModalBottomSheet<String>(
                      context: context,
                      isScrollControlled: true,
                      useSafeArea: true,
                      builder: (_) =>
                          _CreateNotebookSheet(provider: widget.provider),
                    );
                    if (newName != null && mounted) {
                      navigator.pop(newName);
                    }
                  },
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(l10n.newNotebook),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.accentText,
                    side: BorderSide(
                      color: colors.accent.withValues(alpha: 0.3),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotebookTile extends StatelessWidget {
  final String label;
  final Color? color;
  final IconData? icon;
  final Color? iconColor;
  final bool isSelected;
  final VoidCallback onTap;

  const _NotebookTile({
    required this.label,
    this.color,
    this.icon,
    this.iconColor,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      color: isSelected
          ? colors.accent.withValues(alpha: 0.1)
          : colors.surface,
      child: ListTile(
        leading: icon != null
            ? Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: (iconColor ?? colors.textSecondary).withValues(
                    alpha: 0.12,
                  ),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: iconColor == null
                      ? colors.textSecondary
                      : colors.readableText(iconColor!),
                ),
              )
            : Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color?.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.folder_rounded,
                  size: 20,
                  color: color == null
                      ? colors.textSecondary
                      : colors.readableText(color!),
                ),
              ),
        title: Text(
          label,
          style: TextStyle(
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            fontSize: 15,
          ),
        ),
        trailing: isSelected
            ? Icon(Icons.check_circle_rounded,
                color: colors.accentText, size: 22)
            : null,
        onTap: onTap,
      ),
    );
  }
}

class _CreateNotebookSheet extends StatefulWidget {
  final NotesProvider provider;

  const _CreateNotebookSheet({required this.provider});

  @override
  State<_CreateNotebookSheet> createState() => _CreateNotebookSheetState();
}

class _CreateNotebookSheetState extends State<_CreateNotebookSheet> {
  final _nameController = TextEditingController();
  late Color _selectedColor;

  @override
  void initState() {
    super.initState();
    _selectedColor = NotebookInfo.colorFromHex(NotebookInfo.palette.first);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 32,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    AppLocalizations.of(context).newNotebook,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.close,
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              selectAllOnFocus: false,
              textInputAction: TextInputAction.done,
              controller: _nameController,
              autofocus: true,
              maxLength: 60,
              decoration: InputDecoration(
                hintText: l10n.nameLabel,
                filled: true,
                fillColor: colors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
              onSubmitted: (_) => _create(),
            ),
            const SizedBox(height: 20),
            Text(
              l10n.color,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            ColorChoicePicker(
              values: NotebookInfo.palette
                  .map((hex) => NotebookInfo.colorFromHex(hex).toARGB32())
                  .toList(),
              selectedValue: _selectedColor.toARGB32(),
              size: 40,
              title: l10n.color,
              onChanged: (value) =>
                  setState(() => _selectedColor = Color(value)),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _create,
                style: FilledButton.styleFrom(
                  backgroundColor: colors.accent,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  AppLocalizations.of(context).create,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: colors.onAccent,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _create() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    try {
      await widget.provider.createNotebook(name, color: _selectedColor);
    } catch (_) {
      if (mounted) showErrorDialog(l10n.unexpectedError);
      return;
    }
    if (!mounted) return;
    Navigator.pop(context, name);
  }
}
