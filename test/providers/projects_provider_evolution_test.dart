// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/providers/projects_provider.dart';

import '../helpers/mock_storage_service.dart';

Project _project(
  String id, {
  DateTime? updatedAt,
  List<String> tags = const [],
}) => Project(
  id: id,
  title: 'Project $id',
  tags: tags,
  areas: const ['Área'],
  createdAt: DateTime(2026, 1, 1),
  updatedAt: updatedAt ?? DateTime(2026, 3, 1),
);

void main() {
  test('addProject persists tags and areas', () async {
    final storage = MockStorageService();
    final provider = ProjectsProvider(storage: storage);
    await provider.loadProjects();
    final result = await provider.addProject(
      title: 'Con etiquetas',
      tags: const ['project_launch'],
      areas: const ['Salud', 'Trabajo'],
    );
    expect(result.isSuccess, isTrue);
    final stored = (await storage.loadProjects()).single;
    expect(stored.tags, ['project_launch']);
    expect(stored.areas, ['Salud', 'Trabajo']);
  });

  test('favorite changes do not alter updatedAt or reorder Updated', () async {
    final storage = MockStorageService();
    final provider = ProjectsProvider(storage: storage);
    await provider.loadProjects();
    final created = (await provider.addProject(title: 'Fav')).unwrap();
    final before = created.updatedAt;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await provider.toggleFavorite(created.id);
    await provider.flush();
    final after = provider.getProjectById(created.id)!;
    expect(after.isFavorite, isTrue);
    expect(after.updatedAt, before);
    expect((await storage.loadProjects()).single.updatedAt, before);
  });

  test('trash move and restore preserve updatedAt', () async {
    final storage = MockStorageService();
    final provider = ProjectsProvider(storage: storage);
    await provider.loadProjects();
    final created = (await provider.addProject(title: 'Trash')).unwrap();
    await provider.flush();
    final before = created.updatedAt;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(await provider.deleteProject(created.id), isTrue);
    final trashed = (await storage.loadTrashProjects()).single;
    expect(trashed.updatedAt, before);
    expect(trashed.deletedAt, isNotNull);
    expect(await provider.restoreProject(created.id), isTrue);
    expect(provider.getProjectById(created.id)?.updatedAt, before);
    expect(provider.getProjectById(created.id)?.deletedAt, isNull);
  });

  test('link cleanup and tag cleanup preserve updatedAt', () async {
    final storage = MockStorageService();
    await storage.saveProjects([
      _project(
        'p1',
        updatedAt: DateTime(2026, 4, 1),
        tags: const ['project_launch'],
      ),
    ]);
    final provider = ProjectsProvider(storage: storage);
    await provider.loadProjects();
    final before = provider.getProjectById('p1')!.updatedAt;
    await provider.clearTag('project_launch');
    expect(provider.getProjectById('p1')!.tags, isEmpty);
    expect(provider.getProjectById('p1')!.updatedAt, before);
  });

  test('loadProjects migrates legacy tag labels idempotently', () async {
    final storage = MockStorageService();
    await storage.saveProjects([
      _project(
        'p1',
        updatedAt: DateTime(2026, 4, 1),
        tags: const [
          'Lanzamiento',
          'Launch',
          'custom',
          'custom',
          'Evento',
          'Unknown',
        ],
      ),
    ]);
    final provider = ProjectsProvider(storage: storage);
    await provider.loadProjects();
    final migrated = provider.getProjectById('p1')!;
    expect(migrated.tags, [
      'project_launch',
      'custom',
      'project_event',
      'Unknown',
    ]);
    expect(migrated.updatedAt, DateTime(2026, 4, 1));
    expect((await storage.loadProjects()).single.tags, migrated.tags);

    await provider.loadProjects(force: true);
    expect(provider.getProjectById('p1')!.tags, migrated.tags);
    expect((await storage.loadProjects()).single.tags, migrated.tags);
  });

  test('failed link sync rolls back and keeps the previous association', () async {
    final storage = MockStorageService();
    final provider = ProjectsProvider(storage: storage);
    await provider.loadProjects();
    final first = (await provider.addProject(title: 'First')).unwrap();
    final second = (await provider.addProject(title: 'Second')).unwrap();
    await provider.syncItemLink(projectId: first.id, taskId: 'task-1');
    await provider.flush();

    storage.projectSaveError = StateError('disk full');
    await expectLater(
      provider.syncItemLink(projectId: second.id, taskId: 'task-1'),
      throwsA(isA<StateError>()),
    );
    expect(provider.getProjectById(first.id)?.taskIds, ['task-1']);
    expect(provider.getProjectById(second.id)?.taskIds, isEmpty);
    storage.projectSaveError = null;
    await provider.flush();
    final stored = await storage.loadProjects();
    expect(
      stored.firstWhere((project) => project.id == first.id).taskIds,
      ['task-1'],
    );
  });
}
