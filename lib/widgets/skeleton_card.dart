// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import '../config/design/app_colors.dart';
import '../utils/global_settings.dart';
import '../utils/responsive_helper.dart';

class _ShimmerPainter extends StatefulWidget {
  final Widget child;
  const _ShimmerPainter({required this.child});

  @override
  State<_ShimmerPainter> createState() => _ShimmerPainterState();
}

class _ShimmerPainterState extends State<_ShimmerPainter>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    if (shimmerAnimationsEnabled) {
      _controller.repeat();
    }
    _animation = Tween<double>(begin: -2, end: 2).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!shimmerAnimationsEnabled) {
      if (_controller.isAnimating) _controller.stop();
      return widget.child;
    }
    if (!_controller.isAnimating) {
      _controller.repeat();
    }
    final colors = BrainColors.of(context);
    final isLight = Theme.of(context).brightness == Brightness.light;
    final shimmerAlpha = isLight ? 0.06 : 0.12;
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                colors.shimmerHighlight.withValues(alpha: 0.0),
                colors.shimmerHighlight.withValues(alpha: shimmerAlpha),
                colors.shimmerHighlight.withValues(alpha: 0.0),
              ],
              stops: [
                (_animation.value - 1).clamp(0.0, 1.0),
                _animation.value.clamp(0.0, 1.0),
                (_animation.value + 1).clamp(0.0, 1.0),
              ],
            ).createShader(bounds);
          },
          child: child!,
        );
      },
      child: widget.child,
    );
  }
}





class SkeletonTaskCard extends StatelessWidget {
  final double? width;
  final EdgeInsetsGeometry? margin;

  const SkeletonTaskCard({super.key, this.width, this.margin});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      margin: margin ?? const EdgeInsets.only(bottom: 8),
      width: width,
      height: 88,
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: colors.border.withValues(alpha: 0.5),
        ),
      ),
      child: _ShimmerPainter(
        child: Row(
          children: [
            Container(
              width: 4,
              height: double.infinity,
              decoration: BoxDecoration(
                color: colors.shimmerHighlight.withValues(alpha: 0.15),
                borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(10)),
              ),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _shimmerBar(context, width: double.infinity, height: 12),
                    const SizedBox(height: 4),
                    _shimmerBar(context, width: 0.6, height: 9),
                    const Spacer(),
                    Row(
                      children: [
                        _shimmerBar(context, width: 50, height: 8),
                        const SizedBox(width: 12),
                        _shimmerBar(context, width: 70, height: 8),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _shimmerBar(BuildContext context, {required double width, required double height}) {
  final colors = BrainColors.of(context);
  return Container(
    width: width > 1 ? width : null,
    height: height,
    decoration: BoxDecoration(
      color: colors.shimmerHighlight.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(4),
    ),
  );
}

class SkeletonProjectCard extends StatelessWidget {
  final double? width;
  final EdgeInsetsGeometry? margin;

  const SkeletonProjectCard({super.key, this.width, this.margin});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      margin: margin ?? const EdgeInsets.only(bottom: 12),
      width: width,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colors.border.withValues(alpha: 0.5),
        ),
      ),
      child: _ShimmerPainter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: colors.shimmerHighlight.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _shimmerBar(context, width: double.infinity, height: 14),
                      const SizedBox(height: 6),
                      _shimmerBar(context, width: 120, height: 10),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _shimmerBar(context, width: double.infinity, height: 10),
            const SizedBox(height: 6),
            _shimmerBar(context, width: 0.7, height: 10),
            const SizedBox(height: 14),
            _shimmerBar(context, width: double.infinity, height: 8),
            const SizedBox(height: 12),
            Row(
              children: [
                _shimmerBar(context, width: 80, height: 10),
                const Spacer(),
                _shimmerBar(context, width: 80, height: 10),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SkeletonGoalCard extends StatelessWidget {
  final EdgeInsetsGeometry? margin;

  const SkeletonGoalCard({super.key, this.margin});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      margin: margin ?? const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colors.border.withValues(alpha: 0.5),
        ),
      ),
      child: _ShimmerPainter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: colors.shimmerHighlight.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _shimmerBar(context, width: double.infinity, height: 14),
                      const SizedBox(height: 6),
                      _shimmerBar(context, width: 100, height: 10),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _shimmerBar(context, width: double.infinity, height: 8),
            const SizedBox(height: 12),
            Row(
              children: [
                _shimmerBar(context, width: 100, height: 10),
                const Spacer(),
                _shimmerBar(context, width: 60, height: 10),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SkeletonNoteCard extends StatelessWidget {
  final EdgeInsetsGeometry? margin;

  const SkeletonNoteCard({super.key, this.margin});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      margin: margin ?? const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colors.border.withValues(alpha: 0.5),
        ),
      ),
      child: _ShimmerPainter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: colors.shimmerHighlight.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _shimmerBar(context, width: double.infinity, height: 13),
                      const SizedBox(height: 4),
                      _shimmerBar(context, width: 80, height: 9),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _shimmerBar(context, width: double.infinity, height: 9),
            const SizedBox(height: 4),
            _shimmerBar(context, width: 0.85, height: 9),
            const SizedBox(height: 4),
            _shimmerBar(context, width: 0.5, height: 9),
          ],
        ),
      ),
    );
  }
}

class SkeletonStatsGrid extends StatelessWidget {
  final int itemCount;

  const SkeletonStatsGrid({super.key, this.itemCount = 4});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate:
          ResponsiveHelper.cardGridDelegate(context, baseCellHeight: 196),
      children: List.generate(itemCount, (_) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: colors.border.withValues(alpha: 0.5),
          ),
        ),
        child: _ShimmerPainter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _shimmerBar(context, width: 38, height: 38),
              const Spacer(),
              _shimmerBar(context, width: 60, height: 24),
              const SizedBox(height: 4),
              _shimmerBar(context, width: double.infinity, height: 12),
              _shimmerBar(context, width: 100, height: 9),
              const SizedBox(height: 12),
              _shimmerBar(context, width: double.infinity, height: 3),
            ],
          ),
        ),
      )),
    );
  }
}

class SkeletonCard extends StatelessWidget {
  final double height;
  final double width;
  final EdgeInsetsGeometry? margin;

  const SkeletonCard({
    super.key,
    this.height = 120,
    this.width = double.infinity,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      margin: margin ?? const EdgeInsets.only(bottom: 10),
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colors.border.withValues(alpha: 0.5),
        ),
      ),
      child: _ShimmerPainter(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: _shimmerBar(context, width: double.infinity, height: 14),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: _shimmerBar(context, width: 0.6, height: 10),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: Row(
                  children: [
                    _shimmerBar(context, width: 60, height: 20),
                    const SizedBox(width: 6),
                    _shimmerBar(context, width: 50, height: 20),
                    const SizedBox(width: 6),
                    _shimmerBar(context, width: 70, height: 20),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SkeletonList extends StatelessWidget {
  final int itemCount;
  final double itemHeight;

  const SkeletonList({
    super.key,
    this.itemCount = 5,
    this.itemHeight = 120,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: itemCount,
      itemBuilder: (context, index) => SkeletonCard(height: itemHeight),
    );
  }
}

class SkeletonGrid extends StatelessWidget {
  final int itemCount;
  final double baseCellHeight;
  final double maxCellWidth;

  const SkeletonGrid({
    super.key,
    this.itemCount = 6,
    this.baseCellHeight = 140,
    this.maxCellWidth = 250,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      gridDelegate: ResponsiveHelper.cardGridDelegate(
        context,
        baseCellHeight: baseCellHeight,
        maxCellWidth: maxCellWidth,
      ),
      itemCount: itemCount,
      itemBuilder: (context, index) => const SkeletonCard(
        margin: EdgeInsets.zero,
      ),
    );
  }
}

