// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'pagination_bar.dart';

/// A list that shows one page at a time and puts [PaginationControls] after
/// the last card.
///
/// Pull-to-refresh, clamping the current page after an item is deleted and
/// scrolling back to the top after a page change live here so every module
/// behaves the same. [header] scrolls with the first page (used by screens
/// with a capture box or filters above the list) and [empty] is shown once
/// when [items] is empty.
class PaginatedListView<T> extends StatefulWidget {
  const PaginatedListView({
    super.key,
    required this.items,
    required this.itemBuilder,
    required this.onRefresh,
    this.header,
    this.empty,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 80),
    this.initialPageSize = 10,
    this.topInset = 0,
  });

  final List<T> items;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final Future<void> Function() onRefresh;
  final Widget? header;
  final Widget? empty;
  final EdgeInsetsGeometry padding;
  final int initialPageSize;

  /// Extra scrollable padding at the top, used by [CollectionTopLayout] so
  /// the first row starts below the pinned header and notices.
  final double topInset;

  @override
  State<PaginatedListView<T>> createState() => _PaginatedListViewState<T>();
}

class _PaginatedListViewState<T> extends State<PaginatedListView<T>> {
  final ScrollController _scrollController = ScrollController();
  int _page = 0;
  late int _pageSize = widget.initialPageSize < 1 ? 10 : widget.initialPageSize;

  int get _totalPages => math.max(1, (widget.items.length / _pageSize).ceil());

  int get _currentPage => _page.clamp(0, _totalPages - 1);

  @override
  void didUpdateWidget(PaginatedListView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A deletion can leave the list shorter than the current page.
    _page = _currentPage;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _changePage(int page) {
    setState(() => _page = page);
    _scrollToTop();
  }

  void _changePageSize(int size) {
    setState(() {
      _pageSize = size;
      _page = 0;
    });
    _scrollToTop();
  }

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final page = _currentPage;
    final start = page * _pageSize;
    final end = math.min(start + _pageSize, widget.items.length);
    final visible = widget.items.sublist(start, end);
    final headerCount = widget.header == null ? 0 : 1;
    final contentCount = visible.isEmpty
        ? (widget.empty == null ? 0 : 1)
        : visible.length;

    final padding = widget.padding.resolve(Directionality.of(context));
    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      edgeOffset: widget.topInset,
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          padding.left,
          padding.top + widget.topInset,
          padding.right,
          padding.bottom,
        ),
        itemCount: headerCount + contentCount + 1,
        itemBuilder: (context, index) {
          if (headerCount == 1 && index == 0) return widget.header!;
          final contentIndex = index - headerCount;
          if (contentIndex < contentCount) {
            if (visible.isEmpty) return widget.empty!;
            return widget.itemBuilder(context, visible[contentIndex]);
          }
          return PaginationControls(
            currentPage: page,
            totalPages: _totalPages,
            totalItems: widget.items.length,
            pageSize: _pageSize,
            onPageChanged: _changePage,
            onPageSizeChanged: _changePageSize,
            padding: EdgeInsets.zero,
          );
        },
      ),
    );
  }
}
