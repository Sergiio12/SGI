// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../config/design/tokens.dart';
import '../utils/haptic_helper.dart';

/// Purple floating "+" that triggers the active module's creation action.
class QuickCaptureFAB extends StatefulWidget {
  final VoidCallback onPressed;
  final String tooltip;

  const QuickCaptureFAB({
    super.key,
    required this.onPressed,
    required this.tooltip,
  });

  @override
  State<QuickCaptureFAB> createState() => _QuickCaptureFABState();
}

class _QuickCaptureFABState extends State<QuickCaptureFAB> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed && !reduceMotion ? 0.94 : 1.0,
        duration: reduceMotion ? Duration.zero : BrainAnimation.fast,
        curve: Curves.easeOutCubic,
        child: FloatingActionButton(
          onPressed: () {
            HapticHelper.light();
            widget.onPressed();
          },
          tooltip: widget.tooltip,
          backgroundColor: colors.accent,
          foregroundColor: colors.onAccent,
          elevation: 3,
          highlightElevation: 6,
          child: const Icon(Icons.add, size: 24),
        ),
      ),
    );
  }
}
