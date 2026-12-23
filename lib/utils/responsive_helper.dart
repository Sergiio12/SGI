// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

class ResponsiveHelper {
  /// Width at which the app switches from the bottom bar to the sidebar.
  static const double sidebarWidthThreshold = 900;

  static double getHorizontalPadding(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (width < 400) return 12;
    if (width < 600) return 16;
    if (width < 900) return 20;
    return 24;
  }

  static double getVerticalPadding(BuildContext context) {
    return getHorizontalPadding(context);
  }

  static EdgeInsets getResponsivePadding(BuildContext context) {
    final padding = getHorizontalPadding(context);
    return EdgeInsets.symmetric(horizontal: padding, vertical: padding);
  }

  static EdgeInsets getBottomNavSafePadding(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return EdgeInsets.only(bottom: bottom > 0 ? bottom + 8 : 16);
  }

  /// How much the user's font-size preference stretches body text
  /// (1.0 = system default, 1.3 = 130 %).
  ///
  /// Sampled at 14 sp, the size most of the app's secondary text uses, so the
  /// value is a good approximation of the real growth of a text block.
  static double textScaleFactor(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final factor = scaler.scale(14) / 14;
    return factor <= 0 ? 1.0 : factor;
  }

  /// Height for a card in a grid whose content needs [baseCellHeight] at the
  /// default font size, stretched by the user's font-size preference.
  ///
  /// Grid cells do not grow with their content, so a fixed height would clip
  /// (or overflow) the text as soon as the font scale goes up. Card grids must
  /// therefore compute their row height through this helper.
  static double cardCellHeight(BuildContext context, double baseCellHeight) =>
      baseCellHeight * textScaleFactor(context);

  /// Delegate for grids of cards (stat cards, note cards...).
  ///
  /// The number of columns follows the available width — [maxCellWidth] is the
  /// widest a card is allowed to get before another column is added, so phones
  /// keep their two columns while tablets and landscape use the extra room
  /// instead of stretching the cards. The row height comes from
  /// [cardCellHeight], which keeps the content readable at any font scale.
  static SliverGridDelegateWithMaxCrossAxisExtent cardGridDelegate(
    BuildContext context, {
    required double baseCellHeight,
    double maxCellWidth = 250,
    double mainAxisSpacing = 12,
    double crossAxisSpacing = 12,
  }) {
    return SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: maxCellWidth,
      mainAxisExtent: cardCellHeight(context, baseCellHeight),
      mainAxisSpacing: mainAxisSpacing,
      crossAxisSpacing: crossAxisSpacing,
    );
  }
}
