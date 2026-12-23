// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// Metadata for one top-level navigation destination (bottom bar / sidebar).
///
/// This is the single source of truth for the identifier, icon and localized
/// label of every tab, so the home screen, the navigation sidebar and the
/// navbar configuration screen cannot drift apart.
@immutable
class NavTabSpec {
  final String id;
  final IconData icon;

  const NavTabSpec({required this.id, required this.icon});

  /// Localized label for this tab.
  String label(AppLocalizations l10n) {
    switch (id) {
      case 'dashboard':
        return l10n.navDashboard;
      case 'calendar':
        return l10n.calendar;
      case 'tasks':
        return l10n.navTasks;
      case 'projects':
        return l10n.navProjects;
      case 'goals':
        return l10n.navGoals;
      case 'notes':
        return l10n.navNotes;
      case 'diary':
        return l10n.navDiary;
      case 'finance':
        return l10n.navFinance;
      case 'trips':
        return l10n.navTrips;
      case 'parking':
        return l10n.navParking;
      case 'media':
        return l10n.navMedia;
      case 'games':
        return l10n.navGames;
      case 'books':
        return l10n.navBooks;
      case 'medications':
        return l10n.navMedications;
      case 'gym':
        return l10n.navGym;
      default:
        return l10n.appTitle;
    }
  }
}

/// Canonical list of the app's tabs, in navigation order.
class AppNavTabs {
  const AppNavTabs._();

  static const List<NavTabSpec> all = [
    NavTabSpec(id: 'dashboard', icon: Icons.dashboard_outlined),
    NavTabSpec(id: 'calendar', icon: Icons.calendar_month_rounded),
    NavTabSpec(id: 'tasks', icon: Icons.checklist_rounded),
    NavTabSpec(id: 'projects', icon: Icons.folder_open_outlined),
    NavTabSpec(id: 'goals', icon: Icons.track_changes_outlined),
    NavTabSpec(id: 'notes', icon: Icons.sticky_note_2_outlined),
    NavTabSpec(id: 'diary', icon: Icons.auto_stories_rounded),
    NavTabSpec(id: 'finance', icon: Icons.account_balance_wallet_rounded),
    NavTabSpec(id: 'trips', icon: Icons.flight_takeoff_rounded),
    NavTabSpec(id: 'parking', icon: Icons.local_parking_rounded),
    NavTabSpec(id: 'media', icon: Icons.tv_rounded),
    NavTabSpec(id: 'games', icon: Icons.sports_esports_rounded),
    NavTabSpec(id: 'books', icon: Icons.menu_book_rounded),
    NavTabSpec(id: 'medications', icon: Icons.medication_rounded),
    NavTabSpec(id: 'gym', icon: Icons.fitness_center_rounded),
  ];

  /// Const list of ids, derived from [all] so adding a tab cannot forget one.
  static final List<String> ids = List.unmodifiable(
    all.map((tab) => tab.id),
  );

  /// Tab matching [id], or null when the id is unknown.
  static NavTabSpec? maybeById(String id) {
    for (final tab in all) {
      if (tab.id == id) return tab;
    }
    return null;
  }

  /// Tab matching [id]; falls back to the first tab for unknown ids.
  static NavTabSpec byId(String id) => maybeById(id) ?? all.first;

  /// Position of [id] in [all], or -1 when unknown.
  static int indexOf(String id) {
    for (var i = 0; i < all.length; i++) {
      if (all[i].id == id) return i;
    }
    return -1;
  }
}
