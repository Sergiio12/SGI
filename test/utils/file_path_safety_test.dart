// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/utils/file_path_safety.dart';

void main() {
  late Directory root;
  late Directory ownedDirectory;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('sgi_path_safety_');
    ownedDirectory = Directory('${root.path}/note_attachments');
    await ownedDirectory.create();
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  test('accepts regular files within the resolved owned directory', () async {
    final ownedFile = File('${ownedDirectory.path}/photo.jpg');
    await ownedFile.writeAsBytes(<int>[1, 2, 3]);

    expect(
      await isSafeRegularFileWithinDirectory(ownedFile, ownedDirectory),
      isTrue,
    );
  });

  test('rejects traversal and sibling paths with the same string prefix',
      () async {
    final outsideFile = File('${root.path}/note_attachments_backup/photo.jpg');
    await outsideFile.parent.create(recursive: true);
    await outsideFile.writeAsBytes(<int>[1, 2, 3]);
    final siblingPath = File(outsideFile.path);
    final traversalPath = File('${ownedDirectory.path}/../note_attachments_backup/photo.jpg');

    expect(
      await isSafeRegularFileWithinDirectory(siblingPath, ownedDirectory),
      isFalse,
    );
    expect(
      await isSafeRegularFileWithinDirectory(traversalPath, ownedDirectory),
      isFalse,
    );
  });

  test('rejects symlinks even when their target is inside the directory',
      () async {
    if (Platform.isWindows) return;

    final target = File('${ownedDirectory.path}/target.jpg');
    await target.writeAsBytes(<int>[1, 2, 3]);
    final link = Link('${ownedDirectory.path}/linked.jpg');
    await link.create(target.path);

    expect(
      await isSafeRegularFileWithinDirectory(File(link.path), ownedDirectory),
      isFalse,
    );
  });

  test('rejects a symlink used as the ownership directory', () async {
    if (Platform.isWindows) return;

    final alias = Link('${root.path}/attachments_alias');
    await alias.create(ownedDirectory.path);
    final target = File('${ownedDirectory.path}/target.jpg');
    await target.writeAsBytes(<int>[1, 2, 3]);

    expect(
      await isSafeRegularFileWithinDirectory(
        target,
        Directory(alias.path),
      ),
      isFalse,
    );
  });
}
