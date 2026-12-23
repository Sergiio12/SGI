// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../services/app_permissions.dart';
import 'fixed_message_rules.dart';
import 'fixed_messages.dart';
import 'measured_size.dart';
import 'section_tip_banner.dart';

/// The single top area of a collection screen.
///
/// It keeps the hierarchy in one place:
/// 1. success confirmations (root overlay; the app shell reserves their
///    height above this widget),
/// 2. warnings and information (in the scroll flow, they leave with it),
/// 3. the selector and the search/filter header (pinned below the notices),
/// 4. the list or grid.
///
/// The header and the notices are measured after every layout. Their combined
/// height is passed to [builder] as [topInset]; the list adds it as a top
/// padding so its first row starts below the header. The notices are
/// translated by the scroll offset and clipped, which is what makes them
/// disappear naturally while the header stays pinned.
class CollectionTopLayout extends StatefulWidget {
  const CollectionTopLayout({
    super.key,
    required this.header,
    required this.builder,
    this.messages = const [],
    this.collapseMessagesOnScroll = true,
    this.tipScreenId,
  });

  /// Selector + search/filters. It must not contain its own [AppBar].
  final Widget header;

  /// Builds the scrollable content. [topInset] must be added to its top
  /// padding (the paginated list/grid widgets already accept it).
  final Widget Function(BuildContext context, double topInset) builder;

  /// Screen-owned warnings and information. The permission warning is added
  /// automatically; success messages stay in the root overlay.
  final List<FixedMessage> messages;

  /// Whether scrolling the content also scrolls the notices away.
  ///
  /// Lists are their own page scroll, so their padding and the notices move
  /// together. Content with an internal scroll (the tasks agenda grid) is not
  /// a page scroll: letting it collapse the notices leaves their reserved
  /// height as an empty band between the pinned header and the content. Those
  /// screens keep the notices fixed instead.
  final bool collapseMessagesOnScroll;

  /// When set, the section's "Did you know...?" card is rendered in the
  /// scrollable top area instead of floating above the screen.
  final String? tipScreenId;

  @override
  State<CollectionTopLayout> createState() => _CollectionTopLayoutState();
}

class _CollectionTopLayoutState extends State<CollectionTopLayout>
    with WidgetsBindingObserver {
  final ValueNotifier<double> _scrollOffset = ValueNotifier<double>(0);
  double _messagesHeight = 0;
  double _headerHeight = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(AppPermissions.refresh());
  }

  @override
  void didUpdateWidget(CollectionTopLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Switching from the list to the agenda must return the notices to the
    // top; otherwise the offset left by the list keeps them clipped and the
    // agenda reserves an empty band for them.
    if (!widget.collapseMessagesOnScroll && _scrollOffset.value != 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.collapseMessagesOnScroll) {
          _scrollOffset.value = 0;
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(AppPermissions.refresh());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollOffset.dispose();
    super.dispose();
  }

  void _onMessagesSize(Size size) {
    if (!mounted || (size.height - _messagesHeight).abs() <= 0.5) return;
    setState(() => _messagesHeight = size.height);
  }

  void _onHeaderSize(Size size) {
    if (!mounted || (size.height - _headerHeight).abs() <= 0.5) return;
    setState(() => _headerHeight = size.height);
  }

  void _setScrollOffset(double value) {
    if ((_scrollOffset.value - value).abs() > 0.5) {
      _scrollOffset.value = value;
    }
  }

  bool _onScroll(ScrollNotification notification) {
    // A horizontal carousel or the tab pager is not the page scroll. Vertical
    // lists nested one level down (the trips tab pager) still are, so depth is
    // not a reliable filter.
    if (!widget.collapseMessagesOnScroll) return false;
    if (notification.metrics.axis != Axis.vertical) return false;
    final pixels = notification.metrics.pixels;
    final next = pixels < 0 ? 0.0 : pixels;
    if (notification is ScrollUpdateNotification) {
      _setScrollOffset(next);
    } else {
      // End/start notifications can arrive while the viewport is being laid
      // out (applyContentDimensions); notifying listeners there would schedule
      // a build during layout.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _setScrollOffset(next);
      });
    }
    return false;
  }

  bool _onScrollMetrics(ScrollMetricsNotification notification) {
    if (!widget.collapseMessagesOnScroll) return false;
    if (notification.metrics.axis != Axis.vertical) return false;
    // A view switch can attach a new list at offset 0 without a scroll event.
    // Re-reading the metrics there keeps the notices and header in sync.
    final pixels = notification.metrics.pixels;
    final next = pixels < 0 ? 0.0 : pixels;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _setScrollOffset(next);
    });
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return AnimatedBuilder(
      animation: Listenable.merge([
        AppPermissions.status,
        FixedMessageRules.revision,
      ]),
      builder: (context, _) {
        final status = AppPermissions.status.value;
        final globalMessages = FixedMessageRules.resolveGlobal(
          FixedMessageRuleContext(
            context: context,
            screenId: FixedMessageScreenScope.of(context),
            permissions: status,
            onPermissionDismiss: () {},
          ),
        );
        final messages = <FixedMessage>[...globalMessages, ...widget.messages];
        final topInset = _messagesHeight + _headerHeight;
        return SizedBox.expand(
          child: Stack(
            children: [
              Positioned.fill(
                child: NotificationListener<ScrollMetricsNotification>(
                  onNotification: _onScrollMetrics,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _onScroll,
                    child: widget.builder(context, topInset),
                  ),
                ),
              ),
              Positioned.fill(
                child: ClipRect(
                  child: ValueListenableBuilder<double>(
                    valueListenable: _scrollOffset,
                    builder: (context, offset, child) => Transform.translate(
                      offset: Offset(0, -offset),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: child,
                      ),
                    ),
                    child: MeasuredSize(
                      onChanged: _onMessagesSize,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FixedMessageStack(messages: messages),
                          if (widget.tipScreenId != null)
                            SectionTipBanner(screenId: widget.tipScreenId!),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: ValueListenableBuilder<double>(
                  valueListenable: _scrollOffset,
                  builder: (context, offset, child) {
                    final top = math.max(0.0, _messagesHeight - offset);
                    return Padding(
                      padding: EdgeInsets.only(top: top),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: child,
                      ),
                    );
                  },
                  child: Material(
                    color: colors.scaffoldBackground,
                    child: MeasuredSize(
                      onChanged: _onHeaderSize,
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: colors.hairline),
                          ),
                        ),
                        child: widget.header,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
