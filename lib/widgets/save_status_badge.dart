// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';

/// Explicit persistence states shown by editors that save locally.
enum SaveStatus { unchanged, unsaved, saving, saved, error }

/// Small, non-blocking feedback for editors that save locally.
///
/// It intentionally receives translated labels from the caller so the widget
/// stays reusable across notes, tasks, projects, goals and diary entries.
class SaveStatusBadge extends StatelessWidget {
  final SaveStatus status;
  final String savedLabel;
  final String unsavedLabel;
  final String savingLabel;
  final String unchangedLabel;
  final String errorLabel;
  final VoidCallback? onTap;

  const SaveStatusBadge({
    super.key,
    bool isSaving = false,
    bool hasChanges = false,
    bool hasError = false,
    bool isUnchanged = false,
    required this.savedLabel,
    required this.unsavedLabel,
    required this.savingLabel,
    String? unchangedLabel,
    String? errorLabel,
    this.onTap,
  }) : status = isSaving
           ? SaveStatus.saving
           : hasError
           ? SaveStatus.error
           : hasChanges
           ? SaveStatus.unsaved
           : isUnchanged
           ? SaveStatus.unchanged
           : SaveStatus.saved,
       unchangedLabel = unchangedLabel ?? savedLabel,
       errorLabel = errorLabel ?? savedLabel;

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final statusColor = switch (status) {
      SaveStatus.unchanged => colors.textSecondary,
      SaveStatus.unsaved => colors.orange,
      SaveStatus.saving => colors.orange,
      SaveStatus.saved => colors.green,
      SaveStatus.error => colors.red,
    };
    final statusLabel = switch (status) {
      SaveStatus.unchanged => unchangedLabel,
      SaveStatus.unsaved => unsavedLabel,
      SaveStatus.saving => savingLabel,
      SaveStatus.saved => savedLabel,
      SaveStatus.error => errorLabel,
    };
    final statusIcon = switch (status) {
      SaveStatus.unchanged => Icons.remove_circle_outline,
      SaveStatus.unsaved => Icons.edit_outlined,
      SaveStatus.saved => Icons.check_circle,
      SaveStatus.error => Icons.error_outline,
      SaveStatus.saving => null,
    };

    final pill = Container(
      constraints: const BoxConstraints(minHeight: 30),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: statusColor.withValues(alpha: 0.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (statusIcon == null)
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 1.7,
                color: statusColor,
              ),
            )
          else
            Icon(statusIcon, size: 16, color: statusColor),
          const SizedBox(width: 5),
          Text(
            statusLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: colors.readableText(statusColor),
            ),
          ),
        ],
      ),
    );

    return Semantics(
      liveRegion: true,
      button: onTap != null,
      label: statusLabel,
      child: onTap == null
          ? pill
          : GestureDetector(
              onTap: onTap,
              behavior: HitTestBehavior.opaque,
              child: pill,
            ),
    );
  }
}
