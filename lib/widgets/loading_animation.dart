// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../config/design/app_colors.dart';

class LoadingAnimation extends StatefulWidget {
  final AnimationController controller;
  final double progress;

  const LoadingAnimation({
    super.key,
    required this.controller,
    required this.progress,
  });

  @override
  State<LoadingAnimation> createState() => _LoadingAnimationState();
}

class _LoadingAnimationState extends State<LoadingAnimation> {
  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final isLight = Theme.of(context).brightness == Brightness.light;
    final borderAlpha = isLight ? 0.08 : 0.04;
    final glassBg = isLight ? 0.04 : 0.07;
    final glassBorder = isLight ? 0.08 : 0.12;
    return Center(
      child: SizedBox(
        width: 240,
        height: 240,
        child: Stack(
          alignment: Alignment.center,
          children: [
            RotationTransition(
              turns: widget.controller,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 230,
                    height: 230,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colors.border.withValues(alpha: borderAlpha),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.blue,
                        boxShadow: [
                          BoxShadow(
                            color: colors.blue,
                            blurRadius: 6,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            RotationTransition(
              turns: Tween<double>(begin: 0, end: -1).animate(
                CurvedAnimation(
                  parent: widget.controller,
                  curve: Curves.linear,
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 180,
                    height: 180,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colors.accent.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.accent,
                        boxShadow: [
                          BoxShadow(
                            color: colors.accent,
                            blurRadius: 5,
                            spreadRadius: 1.5,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Hero(
                  tag: 'app_logo',
                  flightShuttleBuilder:
                      (
                        flightContext,
                        animation,
                        flightDirection,
                        fromHeroContext,
                        toHeroContext,
                      ) {
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(34),
                          child: Image.asset(
                            'assets/app_icon.png',
                            width: 118,
                            height: 118,
                            fit: BoxFit.contain,
                            color: colors.textPrimary,
                            colorBlendMode: BlendMode.srcIn,
                            excludeFromSemantics: true,
                          ),
                        );
                      },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(34),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        width: 118,
                        height: 118,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(34),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              colors.textPrimary.withValues(alpha: glassBg),
                              colors.textPrimary.withValues(
                                alpha: glassBg * 0.3,
                              ),
                            ],
                          ),
                          border: Border.all(
                            color: colors.textPrimary.withValues(
                              alpha: glassBorder,
                            ),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Color.lerp(
                                colors.accent,
                                colors.blue,
                                widget.progress.clamp(0.0, 1.0),
                              )!.withValues(alpha: 0.22),
                              blurRadius: 40 + (10 * widget.progress),
                              spreadRadius: 1 + widget.progress,
                            ),
                          ],
                        ),
                        child: Image.asset(
                          'assets/app_icon.png',
                          color: colors.textPrimary,
                          colorBlendMode: BlendMode.srcIn,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                  ),
                )
                .animate(
                  onPlay: (controller) => controller.repeat(reverse: true),
                )
                .scale(
                  begin: const Offset(1, 1),
                  end: const Offset(1.03, 1.03),
                  duration: 2000.ms,
                  curve: Curves.easeInOut,
                ),
          ],
        ),
      ),
    );
  }
}
