// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'books_provider.dart';
import 'daily_planner_provider.dart';
import 'diary_provider.dart';
import 'event_type_configs_provider.dart';
import 'events_provider.dart';
import 'finance_provider.dart';
import 'game_provider.dart';
import 'goals_provider.dart';
import 'gym_provider.dart';
import 'media_provider.dart';
import 'medications_provider.dart';
import 'notes_provider.dart';
import 'parking_provider.dart';
import 'projects_provider.dart';
import 'settings_provider.dart';
import 'tags_provider.dart';
import 'tasks_provider.dart';
import 'trips_provider.dart';
import '../services/interfaces/storage_service_interface.dart';
import '../services/storage/file_storage_service.dart';

/// Waits until every provider's debounced writes and the storage index have
/// reached disk. Used before a backup snapshot and before a restore replaces
/// the files a pending save would otherwise overwrite.
Future<void> flushAllProviders(BuildContext context) async {
  final storage = context.read<IStorageService>();
  await Future.wait([
    context.read<TasksProvider>().flush(),
    context.read<ProjectsProvider>().flush(),
    context.read<NotesProvider>().flush(),
    context.read<GoalsProvider>().flush(),
    context.read<DiaryProvider>().flush(),
    context.read<FinanceProvider>().flush(),
    context.read<SettingsProvider>().flush(),
    context.read<TagsProvider>().flushPendingCleanup(),
    context.read<EventsProvider>().flush(),
    context.read<TripsProvider>().flush(),
    context.read<ParkingProvider>().flush(),
    context.read<MediaProvider>().flush(),
    context.read<GameProvider>().flush(),
    context.read<BooksProvider>().flush(),
    context.read<MedicationsProvider>().flush(),
    context.read<GymProvider>().flush(),
    context.read<EventTypeConfigsProvider>().flush(),
    context.read<DailyPlannerProvider>().flush(),
  ]);
  if (storage is FileStorageService) await storage.flushIndex();
}
