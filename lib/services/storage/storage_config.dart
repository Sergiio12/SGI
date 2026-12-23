// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
class StorageConfig {
  StorageConfig._();

  static const String rootDir = 'brain';
  static const String documentsDir = 'documents';
  static const String attachmentsDir = 'attachments';
  static const String metadataDir = 'metadata';
  static const String backupsDir = 'backups';
  static const String trashDir = 'trash';
  static const String tempDir = 'temp';

  static const String indexFile = 'index.json';
  static const String settingsFile = 'settings.json';

  static const int currentSchemaVersion = 1;
}
