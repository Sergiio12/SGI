// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../../../config/design/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../models/finance_asset.dart';

/// Labels, icons and colours shared by the patrimony list and its form.
extension AssetKindUi on AssetKind {
  String label(AppLocalizations l10n) => switch (this) {
    AssetKind.cash => l10n.financeAssetKindCash,
    AssetKind.bank => l10n.financeAssetKindBank,
    AssetKind.investment => l10n.financeAssetKindInvestment,
    AssetKind.property => l10n.financeAssetKindProperty,
    AssetKind.other => l10n.financeAssetKindOther,
  };

  IconData get icon => switch (this) {
    AssetKind.cash => Icons.payments_rounded,
    AssetKind.bank => Icons.account_balance_rounded,
    AssetKind.investment => Icons.trending_up_rounded,
    AssetKind.property => Icons.home_work_rounded,
    AssetKind.other => Icons.savings_rounded,
  };

  Color color(BrainColors colors) => switch (this) {
    AssetKind.cash => colors.green,
    AssetKind.bank => colors.blue,
    AssetKind.investment => colors.purple,
    AssetKind.property => colors.orange,
    AssetKind.other => colors.textSecondary,
  };
}
