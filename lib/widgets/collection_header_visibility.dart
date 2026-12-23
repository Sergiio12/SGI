// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/foundation.dart';

/// Collapses the search header of every module list.
///
/// Tasks, projects, goals, notes and the library screens share the same header,
/// so one state keeps the arrow behaving the same everywhere.
final ValueNotifier<bool> collectionHeaderCollapsed = ValueNotifier<bool>(
  false,
);
