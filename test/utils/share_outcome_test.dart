// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:second_brain/utils/share_outcome.dart';

void main() {
  test('completed, cancelled and unavailable shares are distinguished', () {
    expect(
      shareOutcomeFrom(const ShareResult('ok', ShareResultStatus.success)),
      ShareOutcome.shared,
    );
    expect(
      shareOutcomeFrom(
        const ShareResult('closed', ShareResultStatus.dismissed),
      ),
      ShareOutcome.cancelled,
    );
    expect(shareOutcomeFrom(ShareResult.unavailable), ShareOutcome.failed);
  });
}
