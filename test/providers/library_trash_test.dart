// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/media_item.dart';
import 'package:second_brain/providers/books_provider.dart';
import 'package:second_brain/providers/diary_provider.dart';
import 'package:second_brain/providers/media_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockStorageService storage;

  setUp(() {
    storage = MockStorageService();
  });

  test('books move to trash and can be restored', () async {
    final provider = BooksProvider(storage: storage);
    addTearDown(provider.dispose);
    await provider.loadItems();
    final book = (await provider.addItem(title: 'Dune')).unwrap();
    await provider.flush();

    expect(await provider.deleteItem(book.id), isTrue);
    expect(provider.items, isEmpty);
    expect(storage.trashBooks.single.id, book.id);

    expect(await provider.restoreItem(book), isTrue);
    expect(provider.items.single.id, book.id);
    expect(storage.trashBooks, isEmpty);
  });

  test('media items move to trash and can be restored', () async {
    final provider = MediaProvider(storage: storage);
    addTearDown(provider.dispose);
    await provider.loadItems();
    final item = (await provider.addItem(
      title: 'Arrival',
      mediaType: MediaType.movie,
      externalId: 1,
    )).unwrap();
    await provider.flush();

    expect(await provider.deleteItem(item.id), isTrue);
    expect(provider.items, isEmpty);
    expect(storage.trashMediaItems.single.id, item.id);

    expect(await provider.restoreItem(item), isTrue);
    expect(provider.items.single.id, item.id);
    expect(storage.trashMediaItems, isEmpty);
  });

  test('diary entries keep their photos while in trash', () async {
    final provider = DiaryProvider(storage: storage);
    addTearDown(provider.dispose);
    await provider.loadEntries();
    final photo = await storage.saveAttachment('diary.jpg', [1, 2, 3]);
    final entry = (await provider.addEntry(
      title: 'Playa',
      date: DateTime(2026, 10, 7),
      imagePaths: [photo],
    )).unwrap();
    await provider.flush();

    expect(await provider.deleteEntry(entry.id), isTrue);
    expect(provider.entries, isEmpty);
    expect(storage.trashDiaryEntries.single.id, entry.id);
    expect(await storage.loadAttachment(photo), [1, 2, 3]);

    expect(await provider.restoreEntry(entry), isTrue);
    expect(provider.entries.single.id, entry.id);
    expect(storage.trashDiaryEntries, isEmpty);
    expect(await storage.loadAttachment(photo), [1, 2, 3]);
  });
}
