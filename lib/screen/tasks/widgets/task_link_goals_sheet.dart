// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../config/design/app_colors.dart';
import '../../../l10n/app_localizations.dart';
import '../../../providers/goals_provider.dart';
import '../../../utils/status_helpers.dart';
import '../../../widgets/keyboard_aware_padding.dart';

void showLinkGoalsSheet(
  BuildContext context, {
  required List<String> linkedGoalIds,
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
          final goalsProv = context.read<GoalsProvider>();
          final goals = goalsProv.goals.where((g) {
            if (query.isEmpty) return true;
            return g.title
                .toLowerCase()
                .contains(query.toLowerCase());
          }).toList();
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
                            AppLocalizations.of(context)
                                .linkedGoals,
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
                      hintText: AppLocalizations.of(context).searchGoalsHint,
                      prefixIcon:
                          Icon(Icons.search, size: 20),
                      isDense: true,
                    ),
                    onChanged: (v) => setS(() => query = v),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    // Builder, not a mapped list: the sheet lists every goal
                    // in the app.
                    child: ListView.builder(
                      itemCount: goals.length,
                      itemBuilder: (context, index) {
                        final g = goals[index];
                        final isLinked =
                            linkedGoalIds.contains(g.id);
                        return ListTile(
                          minVerticalPadding: 6,
                          leading: Container(
                            width: 40,
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Color(g.colorValue)
                                  .withValues(alpha: 0.13),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              Icons.track_changes_rounded,
                              size: 20,
                              color: Color(g.colorValue),
                            ),
                          ),
                          title: Text(g.title,
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: colors.textPrimary)),
                          subtitle: Text(g.horizon.label(context),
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
                                  List<String>.from(
                                      linkedGoalIds)
                                    ..add(g.id);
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
