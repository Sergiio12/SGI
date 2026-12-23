// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/utils/status_helpers.dart';

/// The enum → message mapping is shared by cards, details screens and the PDF
/// exporters. A wrong branch here silently shows the wrong status, so every
/// enum value is pinned against the message it must resolve to.
void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final es = lookupAppLocalizations(const Locale('es'));

  group('TaskStatusUI', () {
    test('maps every status to its message', () {
      expect(TaskStatus.pending.labelOf(en), en.statusPending);
      expect(TaskStatus.inProgress.labelOf(en), en.statusInProgress);
      expect(TaskStatus.completed.labelOf(en), en.statusCompleted);
      expect(TaskStatus.cancelled.labelOf(en), en.statusCancelled);

      expect(TaskStatus.pending.labelOf(es), es.statusPending);
      expect(TaskStatus.inProgress.labelOf(es), es.statusInProgress);
      expect(TaskStatus.completed.labelOf(es), es.statusCompleted);
      expect(TaskStatus.cancelled.labelOf(es), es.statusCancelled);
    });
  });

  group('ProjectStatusUI', () {
    test('maps every status to its message', () {
      expect(ProjectStatus.active.labelOf(en), en.active);
      expect(ProjectStatus.paused.labelOf(en), en.paused);
      expect(ProjectStatus.completed.labelOf(en), en.statusCompleted);
      expect(ProjectStatus.abandoned.labelOf(en), en.abandoned);

      expect(ProjectStatus.active.labelOf(es), es.active);
      expect(ProjectStatus.paused.labelOf(es), es.paused);
      expect(ProjectStatus.completed.labelOf(es), es.statusCompleted);
      expect(ProjectStatus.abandoned.labelOf(es), es.abandoned);
    });
  });

  group('TaskPriorityUI', () {
    test('maps every priority to its message', () {
      expect(TaskPriority.low.labelOf(en), en.priorityLow);
      expect(TaskPriority.medium.labelOf(en), en.priorityMedium);
      expect(TaskPriority.high.labelOf(en), en.priorityHigh);
      expect(TaskPriority.urgent.labelOf(en), en.priorityUrgent);

      expect(TaskPriority.low.labelOf(es), es.priorityLow);
      expect(TaskPriority.medium.labelOf(es), es.priorityMedium);
      expect(TaskPriority.high.labelOf(es), es.priorityHigh);
      expect(TaskPriority.urgent.labelOf(es), es.priorityUrgent);
    });
  });

  group('GoalHorizonUI', () {
    test('maps every horizon to its message', () {
      expect(GoalHorizon.monthly.labelOf(en), en.goalMonthly);
      expect(GoalHorizon.quarterly.labelOf(en), en.goalQuarterly);
      expect(GoalHorizon.yearly.labelOf(en), en.goalYearly);

      expect(GoalHorizon.monthly.labelOf(es), es.goalMonthly);
      expect(GoalHorizon.quarterly.labelOf(es), es.goalQuarterly);
      expect(GoalHorizon.yearly.labelOf(es), es.goalYearly);
    });
  });

  group('all labels', () {
    void checkAll(String language, AppLocalizations l10n) {
      final labels = <Enum, String>{
        for (final v in TaskStatus.values) v: v.labelOf(l10n),
        for (final v in ProjectStatus.values) v: v.labelOf(l10n),
        for (final v in TaskPriority.values) v: v.labelOf(l10n),
        for (final v in GoalHorizon.values) v: v.labelOf(l10n),
      };
      labels.forEach((value, label) {
        expect(label.trim(), isNotEmpty,
            reason: '$value has no $language label');
        expect(label, isNot(value.name),
            reason: '$value is not translated in $language');
      });
    }

    test('are never empty and never the raw enum name', () {
      checkAll('en', en);
      checkAll('es', es);
    });

    test('are translated, not copied from the other language', () {
      for (final v in TaskStatus.values) {
        expect(v.labelOf(en), isNot(v.labelOf(es)), reason: '$v');
      }
      for (final v in ProjectStatus.values) {
        expect(v.labelOf(en), isNot(v.labelOf(es)), reason: '$v');
      }
      for (final v in TaskPriority.values) {
        expect(v.labelOf(en), isNot(v.labelOf(es)), reason: '$v');
      }
      for (final v in GoalHorizon.values) {
        expect(v.labelOf(en), isNot(v.labelOf(es)), reason: '$v');
      }
    });
  });
}
