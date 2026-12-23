// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';

/// Confirms a destructive action after a short countdown, so a double tap or a
/// misread dialog cannot delete data immediately.
class CountdownDeleteDialog extends StatefulWidget {
  final String title;
  final String message;
  final String confirmLabel;

  const CountdownDeleteDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
  });

  @override
  State<CountdownDeleteDialog> createState() => _CountdownDeleteDialogState();
}

class _CountdownDeleteDialogState extends State<CountdownDeleteDialog> {
  int _countdown = 5;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_countdown > 0) {
        setState(() => _countdown--);
      } else {
        _timer?.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final canConfirm = _countdown == 0;
    return AlertDialog(
      backgroundColor: colors.card,
      title: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: colors.red, size: 24),
          const SizedBox(width: 10),
          Expanded(child: Text(widget.title)),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.message),
          const SizedBox(height: 20),
          if (!canConfirm)
            Column(
              children: [
                Text(
                  AppLocalizations.of(context).waitSecondsConfirm(_countdown),
                  style: TextStyle(fontSize: 13, color: colors.textSecondary),
                ),
                const SizedBox(height: 8),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 1, end: 0),
                  duration: const Duration(seconds: 5),
                  builder: (_, value, __) => LinearProgressIndicator(
                    value: 1 - value,
                    backgroundColor: colors.textTertiary.withValues(alpha: 0.2),
                  ),
                ),
              ],
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(AppLocalizations.of(context).cancel),
        ),
        FilledButton(
          onPressed: canConfirm ? () => Navigator.pop(context, true) : null,
          style: FilledButton.styleFrom(
            backgroundColor: colors.red.withValues(alpha: 0.8),
            foregroundColor: BrainColors.readableOn(colors.red),
          ),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
