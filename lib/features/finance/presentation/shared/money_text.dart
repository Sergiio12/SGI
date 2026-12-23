// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../../../utils/format_prefs.dart';

enum MoneyVariant { detailed, whole, compact }

/// Centralized monetary presentation. Values are never mutated; currency
/// symbol, grouping, decimals and symbol position come from FormatPrefs.
class MoneyText extends StatelessWidget {
  final double amount;
  final String currencySymbol;
  final MoneyVariant variant;
  final bool signed;
  final TextStyle? style;
  final Color? color;
  final TextAlign? textAlign;
  final int? maxLines;
  final bool softWrap;
  final String? semanticsLabel;

  const MoneyText(
    this.amount, {
    super.key,
    required this.currencySymbol,
    this.variant = MoneyVariant.detailed,
    this.signed = false,
    this.style,
    this.color,
    this.textAlign,
    this.maxLines,
    this.softWrap = true,
    this.semanticsLabel,
  });

  String get formatted {
    final value = signed ? amount.abs() : amount;
    final core = switch (variant) {
      MoneyVariant.detailed => FormatPrefs.formatMoney(
        value,
        symbol: currencySymbol,
      ),
      MoneyVariant.whole => FormatPrefs.formatMoneyWhole(
        value,
        symbol: currencySymbol,
      ),
      MoneyVariant.compact => FormatPrefs.formatMoneyCompact(
        value,
        symbol: currencySymbol,
      ),
    };
    if (!signed) return core;
    return '${amount < 0 ? '−' : '+'}$core';
  }

  @override
  Widget build(BuildContext context) {
    final text = formatted;
    return Semantics(
      label: semanticsLabel ?? text,
      child: ExcludeSemantics(
        child: Text(
          text,
          style: (style ?? const TextStyle()).copyWith(color: color),
          textAlign: textAlign,
          maxLines: maxLines,
          softWrap: softWrap,
        ),
      ),
    );
  }
}
