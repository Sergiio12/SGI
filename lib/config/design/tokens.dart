// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

class BrainSpacing {
  const BrainSpacing._();

  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double xxxxl = 40;
  static const double xxxxxl = 48;
}

class BrainRadius {
  const BrainRadius._();

  static double scaleFactor = 1.0;

  static double scale(double base) => base * scaleFactor;

  static const double none = 0;
  static const double xs = 6;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double full = 100;
}

class BrainElevation {
  const BrainElevation._();

  static const double none = 0;
  static const double low = 2;
  static const double medium = 8;
  static const double high = 24;
}

class BrainAnimation {
  const BrainAnimation._();

  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 250);
  static const Duration slow = Duration(milliseconds: 350);
  static const Duration xslow = Duration(milliseconds: 600);

  static const Curve ease = Curves.easeOutCubic;
  static const Curve spring = Curves.easeOutBack;
  static const Curve bouncy = Curves.easeOutBack;
  static const Curve smooth = Curves.easeInOutCubic;
  static const Curve sharp = Curves.easeInCubic;
}

class BrainShadows {
  const BrainShadows._();

  static List<BoxShadow> subtle(Color color) => [
        BoxShadow(
          color: color.withValues(alpha: 0.05),
          blurRadius: 4,
          offset: const Offset(0, 1),
        ),
      ];

  static List<BoxShadow> glow(Color color) => [
        BoxShadow(
          color: color.withValues(alpha: 0.1),
          blurRadius: 12,
          spreadRadius: -4,
          offset: const Offset(0, 4),
        ),
      ];

  static List<BoxShadow> elevated(Color color) => [
        BoxShadow(
          color: color.withValues(alpha: 0.08),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
        BoxShadow(
          color: color.withValues(alpha: 0.04),
          blurRadius: 16,
          offset: const Offset(0, 8),
        ),
      ];

  static List<BoxShadow> card(Color color) => [
        BoxShadow(
          color: color.withValues(alpha: 0.05),
          blurRadius: 4,
          offset: const Offset(0, 1),
        ),
      ];
}

/// Shared sizing for the calendar module's micro-chips and sheet tags.
class BrainCalendarTokens {
  const BrainCalendarTokens._();

  static const double chipHeight = 22;
  static const double chipFontSize = 11.5;
  static const double chipIconSize = 13;
  static const double tagFontSize = 10.5;
  static const double tagIconSize = 12;
  static const double sheetTitleFontSize = 22;
  static const double rowTitleFontSize = 15;
}
