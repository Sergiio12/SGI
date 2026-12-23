// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:second_brain/models/tag.dart';
import 'package:second_brain/providers/tags_provider.dart';

import '../helpers/in_memory_settings_storage.dart';
import '../helpers/mock_storage_service.dart';

class _DelayedTagStorage extends MockStorageService {
  final started = Completer<void>();
  final release = Completer<void>();
  bool delaySaves = false;

  @override
  Future<void> saveTags(List<Tag> tags) async {
    final snapshot = List<Tag>.from(tags);
    if (delaySaves) {
      if (!started.isCompleted) started.complete();
      await release.future;
    }
    await super.saveTags(snapshot);
  }
}

void main() {
  late MockStorageService storage;
  late TagsProvider provider;

  setUp(() async {
    storage = MockStorageService();
    provider = TagsProvider(storage: storage);
    await provider.loadTags();
  });

  group('TagsProvider - CRUD', () {
    test('loadTags seeds default tags when empty', () {
      expect(provider.tags, isNotEmpty);
      expect(provider.isLoaded, isTrue);
    });

    test('addTag creates a tag', () async {
      final oldCount = provider.tags.length;
      final tag = await provider.addTag(
        name: 'Custom',
        colorValue: 0xFF0000FF,
        type: TagType.task,
      );
      expect(tag.name, 'Custom');
      expect(provider.tags.length, oldCount + 1);
    });

    test('failed addTag rolls back the in-memory tag', () async {
      final before = provider.tags.length;
      storage.tagSaveError = StateError('disk full');

      await expectLater(
        provider.addTag(
          name: 'Must not survive',
          colorValue: 0xFF0000FF,
          type: TagType.task,
        ),
        throwsA(isA<StateError>()),
      );

      expect(provider.tags, hasLength(before));
      expect(
        provider.tags.any((tag) => tag.name == 'Must not survive'),
        isFalse,
      );
    });

    test('updateTag modifies tag', () async {
      final tag = provider.tags.first;
      final updated = tag.copyWith(name: 'Updated Name');
      await provider.updateTag(updated);
      expect(provider.getById(tag.id)?.name, 'Updated Name');
    });

    test('failed updateTag keeps the previous name', () async {
      final tag = provider.tags.first;
      storage.tagSaveError = StateError('disk full');

      await expectLater(
        provider.updateTag(tag.copyWith(name: 'Not saved')),
        throwsA(isA<StateError>()),
      );

      expect(provider.getById(tag.id)?.name, tag.name);
    });

    test(
      'deleteTag persists the removal and restoreTag persists undo',
      () async {
        final tag = await provider.addTag(
          name: 'Delete me',
          colorValue: 0xFFFF0000,
          type: TagType.note,
        );

        expect(await provider.deleteTag(tag.id), isTrue);
        expect(provider.getById(tag.id), isNull);
        expect(storage.savedTags.any((saved) => saved.id == tag.id), isFalse);

        expect(await provider.restoreTag(tag), isTrue);
        expect(provider.getById(tag.id), tag);
        expect(storage.savedTags.any((saved) => saved.id == tag.id), isTrue);
      },
    );

    test('failed deletion restores the tag in memory and storage', () async {
      final tag = await provider.addTag(
        name: 'Keep me',
        colorValue: 0xFF00FF00,
        type: TagType.note,
      );
      storage.tagSaveError = StateError('disk full');

      expect(await provider.deleteTag(tag.id), isFalse);
      expect(provider.getById(tag.id), tag);
      expect(storage.savedTags.any((saved) => saved.id == tag.id), isTrue);
    });

    test('failed undo leaves the tag deleted', () async {
      final tag = await provider.addTag(
        name: 'Undo me',
        colorValue: 0xFF0000FF,
        type: TagType.note,
      );
      expect(await provider.deleteTag(tag.id), isTrue);
      storage.tagSaveError = StateError('disk full');

      expect(await provider.restoreTag(tag), isFalse);
      expect(provider.getById(tag.id), isNull);
      expect(storage.savedTags.any((saved) => saved.id == tag.id), isFalse);
    });

    test('a delayed save cannot resurrect a tag deleted meanwhile', () async {
      final delayed = _DelayedTagStorage();
      final scoped = TagsProvider(storage: delayed);
      addTearDown(scoped.dispose);
      await scoped.loadTags();
      delayed.delaySaves = true;

      final addFuture = scoped.addTag(
        name: 'Race',
        colorValue: 0xFF00AA00,
        type: TagType.note,
      );
      await delayed.started.future;
      final tag = scoped.tags.singleWhere((item) => item.name == 'Race');
      final deleteFuture = scoped.deleteTag(tag.id);

      delayed.release.complete();
      await addFuture;
      expect(await deleteFuture, isTrue);
      expect(delayed.savedTags.any((item) => item.id == tag.id), isFalse);
    });

    test(
      'flushing pending cleanup covers a deletion before app pause',
      () async {
        final cleaned = <String>[];
        provider.onPermanentlyDeleted = (id) async => cleaned.add(id);
        final tag = await provider.addTag(
          name: 'Pause me',
          colorValue: 0xFF0000FF,
          type: TagType.note,
        );

        expect(await provider.deleteTag(tag.id), isTrue);
        expect(cleaned, isEmpty);
        await provider.flushPendingCleanup();
        expect(cleaned, [tag.id]);
      },
    );

    test('seeds and migrates built-in tags in English', () async {
      final previous = Intl.defaultLocale;
      Intl.defaultLocale = 'en';
      try {
        final englishStorage = MockStorageService();
        final english = TagsProvider(storage: englishStorage);
        addTearDown(english.dispose);
        await english.loadTags();
        expect(english.tags.map((tag) => tag.name), contains('🔍 Research'));

        await englishStorage.saveTags(Tag.defaultTagsForType(TagType.note));
        final migrated = TagsProvider(storage: englishStorage);
        addTearDown(migrated.dispose);
        await migrated.loadTags();
        expect(migrated.tags.map((tag) => tag.name), contains('🔍 Research'));
        expect(
          migrated.tags.map((tag) => tag.name),
          isNot(contains('🔍 Investigación')),
        );
      } finally {
        Intl.defaultLocale = previous;
      }
    });

    test('deleting every tag stays empty after a reload', () async {
      final tagStorage = MockStorageService();
      final seedSettings = InMemorySettingsStorage();
      final first = TagsProvider(
        storage: tagStorage,
        seedSettings: seedSettings,
      );
      addTearDown(first.dispose);
      await first.loadTags();
      for (final tag in List<Tag>.of(first.tags)) {
        expect(await first.deleteTag(tag.id), isTrue);
      }
      expect(first.tags, isEmpty);

      final reloaded = TagsProvider(
        storage: tagStorage,
        seedSettings: seedSettings,
      );
      addTearDown(reloaded.dispose);
      await reloaded.loadTags();
      expect(reloaded.tags, isEmpty);
    });
  });

  group('TagsProvider - Quick capture names', () {
    test(
      'findTaskTag resolves ids, exact names and names with a leading icon',
      () async {
        final byId = provider.findTaskTag('urgent');
        expect(byId, isNotNull);
        expect(byId!.type, TagType.task);

        final custom = await provider.addTag(
          name: 'Casa',
          colorValue: 0xFF00FF00,
          type: TagType.task,
        );
        expect(provider.findTaskTag('casa')?.id, custom.id);
        expect(provider.findTaskTag('CASA')?.id, custom.id);
        expect(provider.findTaskTag('missing'), isNull);
      },
    );

    test('names with a leading icon resolve to their tag', () async {
      final tag = await provider.addTag(
        name: '🏠 Casa',
        colorValue: 0xFF00FF00,
        type: TagType.task,
      );
      expect(provider.findTaskTag('casa')?.id, tag.id);
    });

    test(
      'ensureTaskTag creates a missing task tag once and persists it',
      () async {
        final created = await provider.ensureTaskTag('casa');
        expect(created, isNotNull);
        expect(created!.name, 'casa');
        expect(created.type, TagType.task);
        expect(storage.savedTags.any((tag) => tag.id == created.id), isTrue);

        final again = await provider.ensureTaskTag('Casa');
        expect(again?.id, created.id);
        expect(
          provider.tags.where((tag) => tag.name.toLowerCase() == 'casa').length,
          1,
        );
      },
    );

    test(
      'ensureTaskTag leaves no orphan when the tag cannot be saved',
      () async {
        storage.tagSaveError = StateError('disk full');

        expect(await provider.ensureTaskTag('perdida'), isNull);
        expect(provider.tags.any((tag) => tag.name == 'perdida'), isFalse);
      },
    );
  });

  group('TagsProvider - Filtering', () {
    test('getTags filters by type', () {
      final noteTags = provider.getTags(TagType.note);
      expect(noteTags, isNotEmpty);
      for (final tag in noteTags) {
        expect(tag.type, TagType.note);
      }
    });
  });
}
