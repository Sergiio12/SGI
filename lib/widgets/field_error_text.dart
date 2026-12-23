// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';

/// Inline validation for a required field: red text with the error icon under
/// the input. `InputDecoration.error` draws it in the same place the form
/// validators use, without turning the problem into a transient message.
Widget? fieldErrorText(BuildContext context, String? message) {
  if (message == null || message.isEmpty) return null;
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Icon(
        Icons.error_outline_rounded,
        size: 14,
        color: BrainColors.validationError,
      ),
      const SizedBox(width: 4),
      Expanded(
        child: Text(
          message,
          style: const TextStyle(
            fontSize: 12,
            height: 1.3,
            fontWeight: FontWeight.w600,
            color: BrainColors.validationError,
          ),
        ),
      ),
    ],
  );
}

/// Red outline used when a field has a validation error, including fields that
/// normally render borderless (title editors and similar).
OutlineInputBorder validationErrorBorder(
  BuildContext context, {
  double radius = 12,
  double width = 1.6,
}) => OutlineInputBorder(
  borderRadius: BorderRadius.circular(radius),
  borderSide: BorderSide(color: BrainColors.validationError, width: width),
);

/// Applies the shared error message and red outline to an existing decoration.
InputDecoration validationErrorDecoration(
  BuildContext context,
  InputDecoration decoration,
  String? message, {
  double radius = 12,
}) {
  if (message == null || message.isEmpty) {
    return decoration.copyWith(error: null, errorText: null);
  }
  return decoration.copyWith(
    error: fieldErrorText(context, message),
    errorText: null,
    errorBorder:
        decoration.errorBorder ??
        validationErrorBorder(context, radius: radius),
    focusedErrorBorder:
        decoration.focusedErrorBorder ??
        validationErrorBorder(context, radius: radius, width: 2),
  );
}

/// Brings a field with a validation error into view and focuses it when it is
/// an editable input. Long forms can be scrolled far away from the first
/// invalid field when the user taps save.
void revealValidationError(GlobalKey fieldKey, {FocusNode? focusNode}) {
  if (focusNode != null && !focusNode.hasFocus) {
    focusNode.requestFocus();
  }
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final fieldContext = fieldKey.currentContext;
    if (fieldContext == null) return;
    Scrollable.ensureVisible(
      fieldContext,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      alignment: 0.18,
    );
  });
}
