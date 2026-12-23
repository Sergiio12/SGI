// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../core/floating_ui_state.dart';
import '../utils/notification_service_v2.dart';

/// Whether a fixed message belongs to the whole app or to one screen.
///
/// Global messages are resolved from a rule registry and filtered by the
/// current screen; screen messages are created by the screen that owns the
/// context (for example the notes autosave notice or the trips location
/// warning) and are only built there.
enum FixedMessageScope { global, screen }

/// One persistent message shown at the top of a screen.
///
/// Messages of the same kind form a deck: one compact card, two page edges
/// behind it, and a pager to move between them. Success messages are
/// temporary and must not be passed here.
class FixedMessage {
  final String? id;
  final NotificationType type;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onClose;
  final Widget? footer;

  const FixedMessage({
    this.id,
    required this.type,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.onClose,
    this.footer,
  }) : assert(type != NotificationType.success);
}

/// The single top area for fixed messages.
///
/// Warnings and information are grouped separately and each group with two or
/// more messages is drawn as a deck. The deck always looks the same: one card
/// in front, two page edges behind it and a pager below, no matter how many
/// messages are accumulated. The stack is in normal flow, so its screen
/// measures it and the content stays below it.
///
/// While [FloatingUiState.active] is true (bulk selection, a dialog, a bottom
/// sheet or a success confirmation) the stack is offstage. It keeps its deck
/// state and returns as soon as the floating layer closes.
class FixedMessageStack extends StatelessWidget {
  final List<FixedMessage> messages;
  final EdgeInsetsGeometry padding;

  const FixedMessageStack({
    super.key,
    required this.messages,
    this.padding = const EdgeInsets.fromLTRB(16, 4, 16, 8),
  });

  @override
  Widget build(BuildContext context) {
    // A selection bar, a dialog or a popup owns the screen while it is open.
    // Keep the deck state with Offstage so the same message returns when the
    // floating layer closes, and let the parent measure a zero height.
    final stack = ValueListenableBuilder<bool>(
      valueListenable: FloatingUiState.active,
      builder: (context, hidden, child) =>
          Offstage(offstage: hidden, child: child),
      child: _buildStack(context),
    );
    return stack;
  }

  Widget _buildStack(BuildContext context) {
    final visibleMessages = messages
        .where((message) => message.type != NotificationType.success)
        .toList();
    if (visibleMessages.isEmpty) {
      return const SizedBox.shrink();
    }

    final warnings = visibleMessages
        .where(
          (message) =>
              message.type == NotificationType.warning ||
              message.type == NotificationType.error,
        )
        .toList(growable: false);
    final information = visibleMessages
        .where((message) => message.type == NotificationType.info)
        .toList(growable: false);

    // A stack with many long decks must not take over the screen; cap it and
    // let the groups scroll instead.
    final maxHeight = MediaQuery.sizeOf(context).height * 0.45;
    return Padding(
      padding: padding,
      child: Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 560, maxHeight: maxHeight),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (warnings.isNotEmpty)
                  FixedMessageDeck(
                    key: const ValueKey('fixed-messages-warning'),
                    messages: warnings,
                  ),
                if (warnings.isNotEmpty && information.isNotEmpty)
                  const SizedBox(height: 10),
                if (information.isNotEmpty)
                  FixedMessageDeck(
                    key: const ValueKey('fixed-messages-info'),
                    messages: information,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A deck of equal-kind fixed messages.
///
/// One card is visible, two rounded page edges peek above it, and the pager
/// below switches between messages by tap, arrow or horizontal swipe. A group
/// of one is a plain card without page edges or pager.
class FixedMessageDeck extends StatefulWidget {
  final List<FixedMessage> messages;

  const FixedMessageDeck({super.key, required this.messages});

  @override
  State<FixedMessageDeck> createState() => _FixedMessageDeckState();
}

class _FixedMessageDeckState extends State<FixedMessageDeck> {
  int _index = 0;
  double _dragDelta = 0;

  @override
  void didUpdateWidget(FixedMessageDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.messages.isEmpty) {
      _index = 0;
    } else if (_index >= widget.messages.length) {
      _index = widget.messages.length - 1;
    }
  }

  void _select(int index) {
    if (widget.messages.length < 2) return;
    final next = index % widget.messages.length;
    if (next == _index) return;
    setState(() => _index = next);
  }

  void _move(int delta) => _select(_index + delta);

  void _onDragStart(DragStartDetails details) {
    _dragDelta = 0;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    _dragDelta += details.delta.dx;
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final moved = _dragDelta;
    _dragDelta = 0;
    if (velocity.abs() >= 120) {
      _move(velocity < 0 ? 1 : -1);
    } else if (moved.abs() >= 40) {
      _move(moved < 0 ? 1 : -1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    if (messages.isEmpty) return const SizedBox.shrink();
    if (messages.length == 1) {
      return SystemMessageCard(
        type: messages.single.type,
        title: messages.single.title,
        message: messages.single.message,
        actionLabel: messages.single.actionLabel,
        onAction: messages.single.onAction,
        onClose: messages.single.onClose,
        footer: messages.single.footer,
      );
    }

    final colors = BrainColors.of(context);
    final accent = notificationTypeColor(messages.first.type, colors);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragStart: _onDragStart,
          onHorizontalDragUpdate: _onDragUpdate,
          onHorizontalDragEnd: _onDragEnd,
          child: Stack(
            children: [
              Positioned(
                left: 12,
                right: 12,
                top: 0,
                bottom: 6,
                child: _sheet(colors, accent),
              ),
              Positioned(
                left: 6,
                right: 6,
                top: 3,
                bottom: 3,
                child: _sheet(colors, accent),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  // Only the active card sizes the deck: IndexedStack sizes
                  // itself to the tallest message and left a large blank area
                  // under a short card. Offstage keeps the other cards mounted
                  // but out of the layout.
                  child: Stack(
                    children: [
                      for (var i = 0; i < messages.length; i++)
                        Offstage(
                          offstage: i != _index,
                          child: SystemMessageCard(
                            type: messages[i].type,
                            title: messages[i].title,
                            message: messages[i].message,
                            actionLabel: messages[i].actionLabel,
                            onAction: messages[i].onAction,
                            onClose: messages[i].onClose,
                            footer: messages[i].footer,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 3),
        _pager(context, colors, accent),
      ],
    );
  }

  Widget _sheet(BrainColors colors, Color accent) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          accent.withValues(alpha: 0.06),
          colors.cardElevated,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
    );
  }

  Widget _pager(BuildContext context, BrainColors colors, Color accent) {
    final count = widget.messages.length;
    final material = MaterialLocalizations.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _pagerButton(
          tooltip: material.previousPageTooltip,
          icon: Icons.chevron_left_rounded,
          onTap: () => _move(-1),
          color: colors.textTertiary,
        ),
        const SizedBox(width: 2),
        Text(
          '${_index + 1}/$count',
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: colors.textTertiary,
          ),
        ),
        const SizedBox(width: 8),
        for (var i = 0; i < count; i++)
          GestureDetector(
            onTap: () => _select(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              width: i == _index ? 12 : 5,
              height: 5,
              decoration: BoxDecoration(
                color: i == _index
                    ? accent
                    : colors.textTertiary.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        const SizedBox(width: 2),
        _pagerButton(
          tooltip: material.nextPageTooltip,
          icon: Icons.chevron_right_rounded,
          onTap: () => _move(1),
          color: colors.textTertiary,
        ),
      ],
    );
  }

  Widget _pagerButton({
    required String tooltip,
    required IconData icon,
    required VoidCallback onTap,
    required Color color,
  }) {
    return Semantics(
      button: true,
      label: tooltip,
      child: InkResponse(
        onTap: onTap,
        radius: 16,
        child: SizedBox(
          width: 28,
          height: 24,
          child: Icon(icon, size: 16, color: color),
        ),
      ),
    );
  }
}
