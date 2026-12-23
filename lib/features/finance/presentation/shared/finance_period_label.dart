// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:intl/intl.dart';

import '../../../../l10n/app_localizations.dart';
import '../../domain/value_objects/finance_period.dart';

String financePeriodLabel(FinancePeriod period, AppLocalizations l10n) {
  return switch (period.kind) {
    FinancePeriodKind.day => DateFormat.yMMMd(
      l10n.localeName,
    ).format(period.start),
    FinancePeriodKind.month => DateFormat.yMMMM(
      l10n.localeName,
    ).format(period.start),
    FinancePeriodKind.year => '${period.year}',
  };
}
