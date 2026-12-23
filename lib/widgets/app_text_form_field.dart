// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'field_error_text.dart';

/// A [TextFormField] whose validation message is rendered under the input with
/// the shared error icon and colour.
///
/// `TextFormField` only exposes its validation message as a plain string
/// (`InputDecoration.errorText`), which cannot carry the icon. This wrapper
/// keeps the same `Form`/validator contract but supplies `InputDecoration.error`
/// with [fieldErrorText] instead.
class AppTextFormField extends FormField<String> {
  AppTextFormField({
    super.key,
    super.validator,
    super.autovalidateMode,
    TextEditingController? controller,
    String? initialValue,
    FocusNode? focusNode,
    InputDecoration decoration = const InputDecoration(),
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    TextCapitalization textCapitalization = TextCapitalization.none,
    TextAlign textAlign = TextAlign.start,
    TextStyle? style,
    bool autofocus = false,
    bool obscureText = false,
    bool autocorrect = true,
    bool enableSuggestions = true,
    bool readOnly = false,
    int? maxLength,
    MaxLengthEnforcement? maxLengthEnforcement,
    int? maxLines = 1,
    int? minLines,
    List<TextInputFormatter>? inputFormatters,
    Iterable<String>? autofillHints,
    ValueChanged<String>? onChanged,
    VoidCallback? onEditingComplete,
    ValueChanged<String>? onFieldSubmitted,
  }) : super(
         initialValue: controller?.text ?? initialValue,
         builder: (field) {
           final context = field.context;
           return TextField(
             selectAllOnFocus: false,
             controller: controller,
             focusNode: focusNode,
             decoration: decoration.copyWith(
               // The validator already supplies errorText; replace it with the
               // icon row at the same position.
               error: field.hasError
                   ? fieldErrorText(context, field.errorText)
                   : null,
               errorText: null,
             ),
             keyboardType: keyboardType,
             textInputAction: textInputAction,
             textCapitalization: textCapitalization,
             textAlign: textAlign,
             style: style,
             autofocus: autofocus,
             obscureText: obscureText,
             autocorrect: autocorrect,
             enableSuggestions: enableSuggestions,
             readOnly: readOnly,
             maxLength: maxLength,
             maxLengthEnforcement: maxLengthEnforcement,
             maxLines: maxLines,
             minLines: minLines,
             inputFormatters: inputFormatters,
             autofillHints: autofillHints,
             onChanged: (value) {
               field.didChange(value);
               onChanged?.call(value);
             },
             onEditingComplete: onEditingComplete,
             onSubmitted: onFieldSubmitted,
           );
         },
       );
}
