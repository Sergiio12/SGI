// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../../../config/design/app_colors.dart';
import '../../../../widgets/field_error_text.dart';

/// Shared decoration for finance form fields so dialogs do not duplicate
/// border, fill, focus and error styling.
InputDecoration financeInputDecoration(
  BuildContext context, {
  String? hintText,
  String? labelText,
  IconData? prefixIcon,
  String? prefixText,
  String? errorText,
  Color? focusedColor,
  bool dense = false,
  Widget? error,
  Widget? suffixIcon,
}) {
  final colors = BrainColors.of(context);
  final radius = dense ? 10.0 : 12.0;
  final focus = focusedColor ?? colors.accent;
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    isDense: dense,
    hintText: hintText,
    labelText: labelText,
    hintStyle: TextStyle(color: colors.textTertiary, fontSize: dense ? 12 : 14),
    labelStyle: TextStyle(color: colors.textSecondary, fontSize: 13),
    prefixIcon: prefixIcon == null
        ? null
        : Icon(prefixIcon, size: dense ? 16 : 18, color: colors.textTertiary),
    prefixText: prefixText,
    prefixStyle: TextStyle(
      color: dense ? colors.textTertiary : colors.textPrimary,
      fontSize: dense ? 12 : 16,
      fontWeight: dense ? FontWeight.w400 : FontWeight.w700,
    ),
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: colors.surface,
    border: border(colors.border),
    enabledBorder: border(colors.border),
    focusedBorder: border(focus, 2),
    errorBorder: border(colors.red),
    focusedErrorBorder: border(colors.red, 2),
    contentPadding: dense
        ? const EdgeInsets.symmetric(horizontal: 10, vertical: 10)
        : const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    error: error ?? fieldErrorText(context, errorText),
  );
}

class FinanceSheetScaffold extends StatelessWidget {
  final String title;
  final Color accentColor;
  final String? subtitle;
  final List<Widget> children;
  final Widget? footer;
  final VoidCallback? onClose;

  const FinanceSheetScaffold({
    super.key,
    required this.title,
    required this.accentColor,
    this.subtitle,
    required this.children,
    this.footer,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 12, 0),
            child: Row(
              children: [
                Container(
                  width: 6,
                  height: 24,
                  decoration: BoxDecoration(
                    color: accentColor,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.textTertiary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.close,
                    color: colors.textSecondary,
                    size: 20,
                  ),
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: onClose ?? () => Navigator.maybePop(context),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: footer!,
            ),
        ],
      ),
    );
  }
}
