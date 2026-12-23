// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/notes_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  late MockStorageService storage;
  late ProjectsProvider provider;

  setUp(() async {
    storage = MockStorageService();
    provider = ProjectsProvider(storage: storage);
    await provider.loadProjects();
  });

  group('ProjectsProvider - CRUD', () {
    test('loadProjects loads empty list by default', () {
      expect(provider.projects, isEmpty);
      expect(provider.isLoaded, isTrue);
    });

    test('addProject creates a project', () async {
      final result = await provider.addProject(title: 'Test Project');
      expect(result.isSuccess, isTrue);
      final project = result.unwrap();
      expect(project.title, 'Test Project');
      expect(provider.projects.length, 1);
    });

    test(
      'addProject rolls back when the collection cannot be persisted',
      () async {
        storage.projectSaveError = StateError('disk full');

        final result = await provider.addProject(title: 'Lost project');

        expect(result.isFailure, isTrue);
        expect(provider.projects, isEmpty);
      },
    );

    test('addProject with all fields', () async {
      final deadline = DateTime.now().add(const Duration(days: 30));
      final result = await provider.addProject(
        title: 'Full Project',
        description: 'A detailed project',
        emoji: '🚀',
        colorValue: 0xFF00FF00,
        deadline: deadline,
        priority: TaskPriority.high,
        objective: 'Launch MVP',
        goalIds: ['goal-1'],
        tags: ['tech'],
      );
      expect(result.isSuccess, isTrue);
      final project = result.unwrap();
      expect(project.description, 'A detailed project');
      expect(project.emoji, '🚀');
      expect(project.deadline, deadline);
      expect(project.priority, TaskPriority.high);
      expect(project.objective, 'Launch MVP');
      expect(project.goalIds, ['goal-1']);
      expect(project.tags, ['tech']);
    });

    test('updateProject modifies project', () async {
      final result = await provider.addProject(title: 'Original');
      final project = result.unwrap();
      final updated = project.copyWith(title: 'Updated');
      expect(await provider.updateProject(updated), isTrue);
      expect(provider.getProjectById(project.id)?.title, 'Updated');
    });

    test(
      'updateProject rolls back when the collection cannot be persisted',
      () async {
        final project = (await provider.addProject(title: 'Original')).unwrap();
        await provider.flush();
        storage.projectSaveError = StateError('disk full');

        expect(
          await provider.updateProject(project.copyWith(title: 'Lost')),
          isFalse,
        );
        expect(provider.getProjectById(project.id)?.title, 'Original');
      },
    );

    test('clearTaskLink removes the id and persists it', () async {
      final project = (await provider.addProject(
        title: 'Linked project',
        taskIds: const ['task-1'],
      )).unwrap();
      await provider.flush();

      await provider.clearTaskLink('task-1');

      expect(provider.getProjectById(project.id)!.taskIds, isEmpty);
      expect((await storage.loadProjects()).single.taskIds, isEmpty);
    });

    test('getProjectById returns null for missing id', () {
      expect(provider.getProjectById('missing'), isNull);
    });

    test('getProjectsByGoal filters correctly', () async {
      await provider.addProject(title: 'Goal A', goalIds: ['g1']);
      await provider.addProject(title: 'Goal B', goalIds: ['g1']);
      await provider.addProject(title: 'Other', goalIds: ['g2']);
      expect(provider.getProjectsByGoal('g1').length, 2);
      expect(provider.getProjectsByGoal('g2').length, 1);
    });
  });

  group('ProjectsProvider - Status management', () {
    test('projects are grouped by status', () async {
      await provider.addProject(title: 'Active 1');
      await provider.addProject(title: 'Paused', status: ProjectStatus.paused);
      await provider.addProject(
        title: 'Completed',
        status: ProjectStatus.completed,
      );
      expect(provider.activeProjects.length, 1);
      expect(provider.pausedProjects.length, 1);
      expect(provider.completedProjects.length, 1);
    });
  });

  group('ProjectsProvider - Trash Lifecycle', () {
    test('deleteProject moves to trash', () async {
      final result = await provider.addProject(title: 'Delete me');
      final project = result.unwrap();
      await provider.deleteProject(project.id);
      expect(provider.projects, isEmpty);
    });

    test('restoreProject retrieves from trash', () async {
      final result = await provider.addProject(title: 'Restore me');
      final project = result.unwrap();
      expect(await provider.deleteProject(project.id), isTrue);
      expect(await provider.restoreProject(project.id), isTrue);
      expect(await provider.restoreProject(project.id), isFalse);
      expect(provider.projects.length, 1);
    });

    test('permanentDeleteProject removes from trash', () async {
      final result = await provider.addProject(title: 'Forever');
      final project = result.unwrap();
      await provider.deleteProject(project.id);
      expect(await provider.permanentDeleteProject(project.id), isTrue);
    });

    test('permanent deletion detaches active and trashed tasks', () async {
      final testStorage = MockStorageService();
      final tasks = TasksProvider(storage: testStorage);
      await tasks.loadTasks();
      final projects = ProjectsProvider(
        storage: testStorage,
        tasksProvider: tasks,
      );
      await projects.loadProjects();

      final project = (await projects.addProject(
        title: 'Project with tasks',
      )).unwrap();
      final activeTask = (await tasks.addTask(
        title: 'Active task',
        projectId: project.id,
      )).unwrap();
      final trashedTask = (await tasks.addTask(
        title: 'Trashed task',
        projectId: project.id,
      )).unwrap();
      expect(await tasks.deleteTask(trashedTask.id), isTrue);
      expect(await projects.deleteProject(project.id), isTrue);

      expect(await projects.permanentDeleteProject(project.id), isTrue);
      expect(tasks.getTaskById(activeTask.id)?.projectId, isNull);
      expect(
        testStorage.savedTasks
            .firstWhere((task) => task.id == activeTask.id)
            .projectId,
        isNull,
      );
      expect(
        (await testStorage.loadTrashTasks())
            .firstWhere((task) => task.id == trashedTask.id)
            .projectId,
        isNull,
      );
    });

    test('permanent deletion clears the note project link', () async {
      final testStorage = MockStorageService();
      final notes = NotesProvider(storage: testStorage);
      await notes.loadNotes();
      final projects = ProjectsProvider(
        storage: testStorage,
        notesProvider: notes,
      );
      await projects.loadProjects();

      final project = (await projects.addProject(
        title: 'With a note',
      )).unwrap();
      final note = (await notes.addNote(
        title: 'Linked note',
        projectId: project.id,
      )).unwrap();
      expect(await projects.deleteProject(project.id), isTrue);
      expect(await projects.permanentDeleteProject(project.id), isTrue);

      expect(notes.getNoteById(note.id)?.projectId, isNull);
      expect((await testStorage.loadNotes()).single.projectId, isNull);
    });

    test(
      'failed permanent deletion restores task associations and project',
      () async {
        final testStorage = MockStorageService();
        final tasks = TasksProvider(storage: testStorage);
        await tasks.loadTasks();
        final projects = ProjectsProvider(
          storage: testStorage,
          tasksProvider: tasks,
        );
        await projects.loadProjects();

        final project = (await projects.addProject(
          title: 'Keep associations',
        )).unwrap();
        final task = (await tasks.addTask(
          title: 'Linked task',
          projectId: project.id,
        )).unwrap();
        expect(await projects.deleteProject(project.id), isTrue);
        testStorage.trashDeleteError = StateError('disk full');

        expect(await projects.permanentDeleteProject(project.id), isFalse);
        expect(tasks.getTaskById(task.id)?.projectId, project.id);
        expect(
          testStorage.savedTasks
              .firstWhere((item) => item.id == task.id)
              .projectId,
          project.id,
        );
        expect(
          (await testStorage.loadTrashProjects()).any(
            (item) => item.id == project.id,
          ),
          isTrue,
        );
      },
    );
  });

  test('syncItemLink moves a task out of every other project', () async {
    final first = (await provider.addProject(title: 'First')).unwrap();
    final second = (await provider.addProject(title: 'Second')).unwrap();

    await provider.syncItemLink(projectId: first.id, taskId: 'task-1');
    await provider.syncItemLink(projectId: second.id, taskId: 'task-1');

    expect(provider.getProjectById(first.id)?.taskIds, isEmpty);
    expect(provider.getProjectById(second.id)?.taskIds, ['task-1']);
    final stored = await storage.loadProjects();
    expect(
      stored.firstWhere((project) => project.id == first.id).taskIds,
      isEmpty,
    );
    expect(stored.firstWhere((project) => project.id == second.id).taskIds, [
      'task-1',
    ]);
  });

  test('applyItemLinkChanges updates many ids in one pass', () async {
    final first = (await provider.addProject(title: 'First')).unwrap();
    final second = (await provider.addProject(title: 'Second')).unwrap();
    await provider.syncItemLink(projectId: first.id, taskId: 'task-1');

    expect(
      await provider.applyItemLinkChanges(
        projectId: second.id,
        linkedTaskIds: ['task-1', 'task-2'],
        unlinkedTaskIds: ['task-3'],
      ),
      isTrue,
    );

    expect(provider.getProjectById(first.id)?.taskIds, isEmpty);
    expect(
      provider.getProjectById(second.id)?.taskIds,
      unorderedEquals(['task-1', 'task-2']),
    );
    final stored = await storage.loadProjects();
    expect(stored.firstWhere((p) => p.id == first.id).taskIds, isEmpty);
    expect(
      stored.firstWhere((p) => p.id == second.id).taskIds,
      unorderedEquals(['task-1', 'task-2']),
    );
  });
}
