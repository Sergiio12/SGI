// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:intl/date_symbol_data_local.dart';

/// Loads the `intl` date symbols for every supported locale before the suite
/// runs. Production gets these from `flutter_localizations`, but pure Dart unit
/// tests must initialize them explicitly or `DateFormat` throws
/// `LocaleDataException`.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await initializeDateFormatting();
  await testMain();
}
