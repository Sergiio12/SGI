// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../utils/json_numbers.dart';
import 'brain_item.dart';
import 'recurrence_rule.dart';

enum TaskPriority { low, medium, high, urgent }

enum TaskStatus { pending, inProgress, completed, cancelled }

class Task extends BrainItem {
  final String title;
  final String description;
  final TaskPriority priority;
  final TaskStatus status;
  final DateTime? dueDate;
  final double estimatedHours;
  final double? actualHours;
  final int? reminderMinutesBefore;
  final DateTime? lastActivityAt;

  /// Moment the task entered [TaskStatus.completed]. Edits keep it, so
  /// completion counters do not move to the day of the last edit.
  final DateTime? completedAt;
  final String? projectId;
  final List<SubTask> subtasks;
  final List<String> linkedNoteIds;
  final List<String> linkedGoalIds;
  final RecurrenceRule? recurrence;

  /// First due date of a recurring series. It stays fixed while occurrences
  /// advance so `count` and the monthly/yearly day of month keep their phase.
  final DateTime? recurrenceAnchor;
  final String? sourceTaskId;

  /// Explicit answer to "does this task have a time?".
  ///
  /// Null keeps the legacy rule (midnight means date-only). Quick capture sets
  /// it to false when the user typed a time, so a deadline at 00:00 is not
  /// mistaken for an all-day task.
  final bool? dateOnlyDueOverride;
  final bool isArchived;
  final bool isMilestone;
  final int? colorValue;

  Task({
    required super.id,
    required this.title,
    this.description = '',
    this.priority = TaskPriority.medium,
    this.status = TaskStatus.pending,
    this.dueDate,
    this.estimatedHours = 1,
    this.actualHours,
    this.reminderMinutesBefore,
    this.lastActivityAt,
    this.completedAt,
    this.projectId,
    this.subtasks = const [],
    this.linkedNoteIds = const [],
    this.linkedGoalIds = const [],
    this.recurrence,
    this.recurrenceAnchor,
    this.sourceTaskId,
    this.dateOnlyDueOverride,
    this.isArchived = false,
    this.isMilestone = false,
    this.colorValue,
    super.tags = const [],
    super.isFavorite = false,
    super.isDeleted = false,
    required super.createdAt,
    required super.updatedAt,
  });

  double get progress {
    if (subtasks.isEmpty) return status == TaskStatus.completed ? 1.0 : 0.0;
    final completed = subtasks.where((s) => s.isDone).length;
    return completed / subtasks.length;
  }

  bool get isOverdue => isOverdueAt(DateTime.now());

  /// A date picked in the calendar has no meaningful hour; midnight is the
  /// storage marker, not a deadline at the start of the day.
  static bool isDateOnlyValue(DateTime date) =>
      date.hour == 0 &&
      date.minute == 0 &&
      date.second == 0 &&
      date.millisecond == 0 &&
      date.microsecond == 0;

  static bool isOverdueDate(
    DateTime dueDate,
    DateTime now, {
    bool? isDateOnly,
  }) {
    final dateOnly = isDateOnly ?? isDateOnlyValue(dueDate);
    if (dateOnly) {
      final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
      final today = DateTime(now.year, now.month, now.day);
      return dueDay.isBefore(today);
    }
    return dueDate.isBefore(now);
  }

  bool get isDateOnlyDue =>
      dateOnlyDueOverride ?? (dueDate != null && isDateOnlyValue(dueDate!));

  /// Reference instant for pre-due reminders. Date-only tasks are due at the
  /// end of their day, but a useful reminder is sent in the morning.
  DateTime? get reminderBase {
    final due = dueDate;
    if (due == null) return null;
    return isDateOnlyDue ? DateTime(due.year, due.month, due.day, 9) : due;
  }

  /// Instant at which a date-only task becomes overdue.
  DateTime? get overdueBase {
    final due = dueDate;
    if (due == null) return null;
    return isDateOnlyDue ? DateTime(due.year, due.month, due.day, 23, 59) : due;
  }

  /// [isOverdue] against an explicit [now], so callers that already resolved
  /// the current time (or a test clock) do not read the wall clock again.
  bool isOverdueAt(DateTime now) =>
      dueDate != null &&
      isOverdueDate(dueDate!, now, isDateOnly: isDateOnlyDue) &&
      status != TaskStatus.completed &&
      status != TaskStatus.cancelled;

  bool get isActive =>
      status != TaskStatus.completed && status != TaskStatus.cancelled;

  Task copyWith({
    String? title,
    String? description,
    TaskPriority? priority,
    TaskStatus? status,
    DateTime? dueDate,
    double? estimatedHours,
    double? actualHours,
    int? reminderMinutesBefore,
    DateTime? lastActivityAt,
    DateTime? completedAt,
    String? projectId,
    List<SubTask>? subtasks,
    List<String>? linkedNoteIds,
    List<String>? linkedGoalIds,
    List<String>? tags,
    RecurrenceRule? recurrence,
    DateTime? recurrenceAnchor,
    String? sourceTaskId,
    bool? dateOnlyDueOverride,
    bool clearDateOnlyDueOverride = false,
    bool? isArchived,
    bool? isMilestone,
    bool? isFavorite,
    bool? isDeleted,
    int? colorValue,
    bool clearColorValue = false,
    bool clearDueDate = false,
    bool clearActualHours = false,
    bool clearReminder = false,
    bool clearLastActivity = false,
    bool clearCompletedAt = false,
    bool clearProjectId = false,
    bool clearRecurrence = false,
    bool clearRecurrenceAnchor = false,
    bool clearSourceTaskId = false,
  }) {
    final nextStatus = status ?? this.status;
    final isCompleted = nextStatus == TaskStatus.completed;
    final nextCompletedAt = isCompleted
        ? (clearCompletedAt
              ? null
              : (completedAt ??
                    (this.status == TaskStatus.completed
                        ? (this.completedAt ?? updatedAt)
                        : DateTime.now())))
        : null;
    return Task(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      priority: priority ?? this.priority,
      status: nextStatus,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      estimatedHours: estimatedHours ?? this.estimatedHours,
      actualHours: clearActualHours ? null : (actualHours ?? this.actualHours),
      reminderMinutesBefore: clearReminder
          ? null
          : (reminderMinutesBefore ?? this.reminderMinutesBefore),
      lastActivityAt: clearLastActivity
          ? null
          : (lastActivityAt ?? this.lastActivityAt),
      completedAt: nextCompletedAt,
      projectId: clearProjectId ? null : (projectId ?? this.projectId),
      subtasks: subtasks ?? this.subtasks,
      linkedNoteIds: linkedNoteIds ?? this.linkedNoteIds,
      linkedGoalIds: linkedGoalIds ?? this.linkedGoalIds,
      tags: tags ?? this.tags,
      recurrence: clearRecurrence ? null : (recurrence ?? this.recurrence),
      recurrenceAnchor: clearRecurrence || clearRecurrenceAnchor
          ? null
          : (recurrenceAnchor ?? this.recurrenceAnchor),
      sourceTaskId: clearSourceTaskId
          ? null
          : (sourceTaskId ?? this.sourceTaskId),
      dateOnlyDueOverride: clearDateOnlyDueOverride
          ? null
          : (dateOnlyDueOverride ?? this.dateOnlyDueOverride),
      isArchived: isArchived ?? this.isArchived,
      isMilestone: isMilestone ?? this.isMilestone,
      colorValue: clearColorValue ? null : (colorValue ?? this.colorValue),
      isFavorite: isFavorite ?? this.isFavorite,
      isDeleted: isDeleted ?? this.isDeleted,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'priority': priority.name,
    'status': status.name,
    'dueDate': dueDate?.toIso8601String(),
    'estimatedHours': estimatedHours,
    'actualHours': actualHours,
    'reminderMinutesBefore': reminderMinutesBefore,
    'lastActivityAt': lastActivityAt?.toIso8601String(),
    'completedAt': completedAt?.toIso8601String(),
    'projectId': projectId,
    'subtasks': subtasks.map((s) => s.toJson()).toList(),
    'linkedNoteIds': linkedNoteIds,
    'linkedGoalIds': linkedGoalIds,
    'tags': tags,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    if (recurrence != null) 'recurrence': recurrence!.toJson(),
    if (recurrenceAnchor != null)
      'recurrenceAnchor': recurrenceAnchor!.toIso8601String(),
    if (sourceTaskId != null) 'sourceTaskId': sourceTaskId,
    if (dateOnlyDueOverride != null) 'dateOnlyDue': dateOnlyDueOverride,
    if (isArchived) 'isArchived': isArchived,
    'isMilestone': isMilestone,
    'isFavorite': isFavorite,
    'isDeleted': isDeleted,
    if (colorValue != null) 'colorValue': colorValue,
  };

  factory Task.fromJson(Map<String, dynamic> json) => Task(
    id: json['id'],
    title: json['title'],
    description: json['description'] ?? '',
    priority: _priorityFromJson(json['priority']),
    status: _statusFromJson(json['status']),
    dueDate: json['dueDate'] != null ? DateTime.parse(json['dueDate']) : null,
    estimatedHours: jsonDouble(json['estimatedHours']) ?? 1,
    actualHours: jsonDouble(json['actualHours']),
    reminderMinutesBefore: json['reminderMinutesBefore'],
    lastActivityAt: json['lastActivityAt'] != null
        ? DateTime.parse(json['lastActivityAt'])
        : null,
    completedAt: json['completedAt'] != null
        ? DateTime.parse(json['completedAt'])
        : null,
    projectId: json['projectId'],
    subtasks:
        (json['subtasks'] as List<dynamic>?)
            ?.map((s) => SubTask.fromJson(s))
            .toList() ??
        [],
    linkedNoteIds: List<String>.from(json['linkedNoteIds'] ?? []),
    linkedGoalIds: List<String>.from(json['linkedGoalIds'] ?? []),
    tags: List<String>.from(json['tags'] ?? []),
    recurrence: json['recurrence'] != null
        ? RecurrenceRule.fromJson(json['recurrence'])
        : null,
    recurrenceAnchor: json['recurrenceAnchor'] != null
        ? DateTime.parse(json['recurrenceAnchor'])
        : null,
    sourceTaskId: json['sourceTaskId'],
    dateOnlyDueOverride: json['dateOnlyDue'] as bool?,
    isArchived: json['isArchived'] ?? false,
    isMilestone: json['isMilestone'] == true,
    isFavorite: json['isFavorite'] ?? false,
    isDeleted: json['isDeleted'] ?? false,
    colorValue: json['colorValue'] as int?,
    createdAt: DateTime.parse(json['createdAt']),
    updatedAt: DateTime.parse(json['updatedAt']),
  );
}

TaskPriority _priorityFromJson(Object? value) {
  if (value is String) {
    for (final priority in TaskPriority.values) {
      if (priority.name == value) return priority;
    }
  }

  if (value is int && value >= 0 && value < TaskPriority.values.length) {
    return TaskPriority.values[value];
  }

  return TaskPriority.medium;
}

TaskStatus _statusFromJson(Object? value) {
  if (value is String) {
    switch (value) {
      case 'todo':
      case 'pending':
        return TaskStatus.pending;
      case 'inProgress':
        return TaskStatus.inProgress;
      case 'inReview':
        return TaskStatus.inProgress;
      case 'done':
      case 'completed':
        return TaskStatus.completed;
      case 'archived':
      case 'cancelled':
        return TaskStatus.cancelled;
    }
  }

  if (value is int) {
    switch (value) {
      case 0:
        return TaskStatus.pending;
      case 1:
        return TaskStatus.inProgress;
      case 2:
        return TaskStatus.completed;
      case 3:
        return TaskStatus.cancelled;
    }
  }

  return TaskStatus.pending;
}

class SubTask {
  final String id;
  final String title;
  final bool isDone;

  const SubTask({required this.id, required this.title, this.isDone = false});

  SubTask copyWith({String? title, bool? isDone}) => SubTask(
    id: id,
    title: title ?? this.title,
    isDone: isDone ?? this.isDone,
  );

  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'isDone': isDone};

  factory SubTask.fromJson(Map<String, dynamic> json) => SubTask(
    id: json['id'],
    title: json['title'],
    isDone: json['isDone'] ?? false,
  );
}
