// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'pagination_bar.dart';

/// One page of a card grid followed by [PaginationControls].
///
/// Same pagination and pull-to-refresh behaviour as [PaginatedListView], but
/// the cards flow in as many columns as fit the available width. The library
/// screens use it to show their covers at full size.
class PaginatedGridView<T> extends StatefulWidget {
  const PaginatedGridView({
    super.key,
    required this.items,
    required this.itemBuilder,
    required this.onRefresh,
    this.padding = const EdgeInsets.fromLTRB(12, 10, 12, 4),
    this.initialPageSize = 20,
    this.maxCrossAxisExtent = 210,
    this.childAspectRatio = 0.52,
    this.mainAxisSpacing = 12,
    this.crossAxisSpacing = 10,
    this.topInset = 0,
  });

  final List<T> items;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final Future<void> Function() onRefresh;
  final EdgeInsetsGeometry padding;
  final int initialPageSize;
  final double maxCrossAxisExtent;
  final double childAspectRatio;
  final double mainAxisSpacing;
  final double crossAxisSpacing;

  /// Extra scrollable padding at the top, used by [CollectionTopLayout] so
  /// the first row starts below the pinned header and notices.
  final double topInset;

  @override
  State<PaginatedGridView<T>> createState() => _PaginatedGridViewState<T>();
}

class _PaginatedGridViewState<T> extends State<PaginatedGridView<T>> {
  final ScrollController _scrollController = ScrollController();
  int _page = 0;
  late int _pageSize = widget.initialPageSize < 1 ? 20 : widget.initialPageSize;

  int get _totalPages => math.max(1, (widget.items.length / _pageSize).ceil());

  int get _currentPage => _page.clamp(0, _totalPages - 1);

  @override
  void didUpdateWidget(PaginatedGridView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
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

    final padding = widget.padding.resolve(Directionality.of(context));
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            edgeOffset: widget.topInset,
            child: GridView.builder(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                padding.left,
                padding.top + widget.topInset,
                padding.right,
                padding.bottom,
              ),
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: widget.maxCrossAxisExtent,
                childAspectRatio: widget.childAspectRatio,
                mainAxisSpacing: widget.mainAxisSpacing,
                crossAxisSpacing: widget.crossAxisSpacing,
              ),
              itemCount: visible.length,
              itemBuilder: (context, index) =>
                  widget.itemBuilder(context, visible[index]),
            ),
          ),
        ),
        PaginationControls(
          currentPage: page,
          totalPages: _totalPages,
          totalItems: widget.items.length,
          pageSize: _pageSize,
          onPageChanged: _changePage,
          onPageSizeChanged: _changePageSize,
        ),
      ],
    );
  }
}
