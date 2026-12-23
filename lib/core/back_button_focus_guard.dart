// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart' show QuillRawEditorState;

/// Consumes the first system back press while a text field has focus.
///
/// Android usually lets the keyboard consume that press, but when the event
/// reaches Flutter the default route pop closed the screen while the field was
/// still focused. Unfocusing first matches the native expectation: the first
/// back dismisses the field/keyboard, the next one navigates.
///
/// Registered in `main()` before `runApp`; observers are called in registration
/// order, so this runs before `WidgetsApp` pops the navigator.
class BackButtonFocusGuard with WidgetsBindingObserver {
  const BackButtonFocusGuard();

  @override
  Future<bool> didPopRoute() async {
    final focus = FocusManager.instance.primaryFocus;
    if (focus == null || !focus.hasFocus) return false;
    final context = focus.context;
    if (context == null) return false;
    // A field on a route that is no longer current must not consume a back
    // press meant for the route on top of it.
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;
    // Only editable text fields are handled. Buttons, lists, dropdowns and
    // date pickers must keep their normal back behaviour. Quill uses its own
    // raw editor instead of EditableText.
    final isTextField =
        context.findAncestorStateOfType<EditableTextState>() != null ||
        context.findAncestorStateOfType<QuillRawEditorState>() != null;
    if (!isTextField) return false;
    focus.unfocus();
    return true;
  }
}
