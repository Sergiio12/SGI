// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../l10n/app_localizations.dart';

/// Built-in project-template text is resolved at the time a project is
/// created, so saved project/task content remains ordinary user data.
typedef ProjectTemplateText = String Function(AppLocalizations l10n);

class ProjectTemplateTask {
  const ProjectTemplateTask({
    required this.title,
    this.isMilestone = false,
  });

  final ProjectTemplateText title;
  final bool isMilestone;

  String localizedTitle(AppLocalizations l10n) => title(l10n);
}

class ProjectTemplate {
  const ProjectTemplate({
    required this.id,
    required this.name,
    required this.objective,
    required this.tagId,
    required this.tag,
    required this.emoji,
    required this.colorValue,
    required this.tasks,
  });

  final String id;
  final ProjectTemplateText name;
  final ProjectTemplateText objective;

  /// Stable tag id persisted on projects; [tag] is only the localized label
  /// used when the catalog has not been loaded yet.
  final String tagId;
  final ProjectTemplateText tag;
  final String emoji;
  final int colorValue;
  final List<ProjectTemplateTask> tasks;

  String localizedName(AppLocalizations l10n) => name(l10n);
  String localizedObjective(AppLocalizations l10n) => objective(l10n);
  String localizedTagName(AppLocalizations l10n) => tag(l10n);
  List<String> get stableTagIds => [tagId];
}

final List<ProjectTemplate> builtInProjectTemplates =
    List<ProjectTemplate>.unmodifiable([
  ProjectTemplate(
    id: 'product_launch',
    name: (l10n) => l10n.projectTemplateLaunchName,
    objective: (l10n) => l10n.projectTemplateLaunchObjective,
    tagId: 'project_launch',
    tag: (l10n) => l10n.projectTemplateLaunchTag,
    emoji: '🚀',
    colorValue: 0xFF3B82F6,
    tasks: [
      ProjectTemplateTask(
        title: (l10n) => l10n.projectTemplateLaunchScopeTask,
      ),
      ProjectTemplateTask(
        title: (l10n) => l10n.projectTemplateLaunchMaterialsTask,
      ),
      ProjectTemplateTask(
        title: (l10n) => l10n.projectTemplateLaunchReviewTask,
        isMilestone: true,
      ),
    ],
  ),
  ProjectTemplate(
    id: 'learning_plan',
    name: (l10n) => l10n.projectTemplateLearningName,
    objective: (l10n) => l10n.projectTemplateLearningObjective,
    tagId: 'project_learning',
    tag: (l10n) => l10n.projectTemplateLearningTag,
    emoji: '📚',
    colorValue: 0xFF8B5CF6,
    tasks: [
      ProjectTemplateTask(
        title: (l10n) => l10n.projectTemplateLearningGoalTask,
      ),
      ProjectTemplateTask(
        title: (l10n) => l10n.projectTemplateLearningResourcesTask,
      ),
      ProjectTemplateTask(
        title: (l10n) => l10n.projectTemplateLearningDemonstrateTask,
        isMilestone: true,
      ),
    ],
  ),
  ProjectTemplate(
    id: 'event_plan',
    name: (l10n) => l10n.projectTemplateEventName,
    objective: (l10n) => l10n.projectTemplateEventObjective,
    tagId: 'project_event',
    tag: (l10n) => l10n.projectTemplateEventTag,
    emoji: '🎉',
    colorValue: 0xFFEC4899,
    tasks: [
      ProjectTemplateTask(
        title: (l10n) => l10n.projectTemplateEventScopeTask,
      ),
      ProjectTemplateTask(
        title: (l10n) => l10n.projectTemplateEventLogisticsTask,
      ),
      ProjectTemplateTask(
        title: (l10n) => l10n.projectTemplateEventHostTask,
        isMilestone: true,
      ),
    ],
  ),
]);
