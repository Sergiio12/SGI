// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../config/design/app_colors.dart';
import '../../../l10n/app_localizations.dart';
import '../../../providers/notes_provider.dart';
import '../../../widgets/keyboard_aware_padding.dart';

void showLinkNotesSheet(
  BuildContext context, {
  required List<String> linkedNoteIds,
  required ValueChanged<List<String>> onChanged,
}) {
  final colors = BrainColors.of(context);
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      final l10n = AppLocalizations.of(context);
      String query = '';
      return StatefulBuilder(
        builder: (sCtx, setS) {
          final notesProv = context.read<NotesProvider>();
          final notes = query.isEmpty
              ? notesProv.notes
              : notesProv.filteredNotes(searchQuery: query);
          return KeyboardAwarePadding(
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.75,
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                            AppLocalizations.of(context).notes,
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary)),
                      ),
                      IconButton(
                        tooltip: l10n.close,
                        icon: Icon(Icons.close,
                            color: colors.textSecondary),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    selectAllOnFocus: false,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => FocusScope.of(context).unfocus(),
                    decoration: InputDecoration(
                      hintText:
                          AppLocalizations.of(context).searchInNotes,
                      prefixIcon:
                          const Icon(Icons.search, size: 20),
                      isDense: true,
                    ),
                    onChanged: (v) => setS(() => query = v),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    // Builder, not a mapped list: this sheet shows every note
                    // in the app and building them all at once stalls the
                    // opening frame.
                    child: ListView.builder(
                      itemCount: notes.length,
                      itemBuilder: (context, index) {
                        final n = notes[index];
                        final isLinked =
                            linkedNoteIds.contains(n.id);
                        return ListTile(
                          minVerticalPadding: 6,
                          leading: Container(
                            width: 40,
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: colors.blue.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Text(n.emoji,
                                style: const TextStyle(fontSize: 20)),
                          ),
                          title: Text(n.title,
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: colors.textPrimary)),
                          subtitle: Text(n.notebook,
                              style: TextStyle(
                                  fontSize: 12.5,
                                  color: colors.textTertiary)),
                          trailing: isLinked
                              ? Icon(
                                  Icons.check_circle_rounded,
                                  size: 22,
                                  color: colors.readableText(colors.green),
                                )
                              : null,
                          onTap: () {
                            if (!isLinked) {
                              final updated =
                                  List<String>.from(linkedNoteIds)
                                    ..add(n.id);
                              onChanged(updated);
                            }
                            Navigator.pop(ctx);
                          },
                        );
                      },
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
