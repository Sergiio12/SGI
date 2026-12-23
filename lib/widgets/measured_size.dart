// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Reports its child's size after every layout change.
///
/// Used by the collapsing message areas: the header height changes when a
/// message is dismissed, expanded or hidden, and the content must reflow in
/// the same frame without stale padding.
class MeasuredSize extends SingleChildRenderObjectWidget {
  const MeasuredSize({
    super.key,
    required this.onChanged,
    required super.child,
  });

  final ValueChanged<Size> onChanged;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderMeasuredSize(onChanged);
  }

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderMeasuredSize).onChanged = onChanged;
  }
}

class _RenderMeasuredSize extends RenderProxyBox {
  _RenderMeasuredSize(this.onChanged);

  ValueChanged<Size> onChanged;
  Size? _lastSize;

  @override
  void performLayout() {
    super.performLayout();
    final next = size;
    if (next == _lastSize) return;
    _lastSize = next;
    WidgetsBinding.instance.addPostFrameCallback((_) => onChanged(next));
  }
}
