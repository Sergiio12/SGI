// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import 'shell/finance_shell.dart';
import '../domain/value_objects/finance_period.dart';

export 'shell/finance_shell.dart'
    show FinanceDestination;

class FinanceScreen extends StatelessWidget {
  final String? initialTransactionId;

  /// Full transaction register without the shell chrome (legacy route used by
  /// the search results and the visual harness).
  final bool transactionsOnly;

  /// Lets the host SGI shell return to its previous module.
  final VoidCallback? onExitToSgi;

  final FinanceDestination? initialDestination;
  final FinancePeriod? initialPeriod;

  const FinanceScreen({
    super.key,
    this.initialTransactionId,
    this.transactionsOnly = false,
    this.onExitToSgi,
    this.initialDestination,
    this.initialPeriod,
  });

  @override
  Widget build(BuildContext context) {
    return FinanceShell(
      initialTransactionId: initialTransactionId,
      transactionsOnly: transactionsOnly,
      onExitToSgi: onExitToSgi,
      initialDestination: initialDestination,
      initialPeriod: initialPeriod,
    );
  }
}
