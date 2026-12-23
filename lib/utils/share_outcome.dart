// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:share_plus/share_plus.dart';

/// Result of an explicit share action.
///
/// "Cancelled" is distinct from "failed": the user closed the share sheet, so
/// there is nothing to confirm and no error to report.
enum ShareOutcome { shared, cancelled, failed }

ShareOutcome shareOutcomeFrom(ShareResult result) {
  switch (result.status) {
    case ShareResultStatus.success:
      return ShareOutcome.shared;
    case ShareResultStatus.dismissed:
      return ShareOutcome.cancelled;
    case ShareResultStatus.unavailable:
      return ShareOutcome.failed;
  }
}
