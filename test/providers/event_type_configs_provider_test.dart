// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/providers/event_type_configs_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  late MockStorageService storage;
  late EventTypeConfigsProvider provider;

  setUp(() async {
    storage = MockStorageService();
    provider = EventTypeConfigsProvider(storage: storage);
    await provider.loadConfigs();
  });

  test('delete and restore persist an event type configuration', () async {
    final config = provider.allConfigs.first;

    expect(await provider.deleteConfig(config.id), isTrue);
    expect(provider.getConfigById(config.id), isNull);
    expect(storage.savedEventTypeConfigs.any((saved) => saved.id == config.id), isFalse);

    expect(await provider.restoreConfig(config), isTrue);
    expect(provider.getConfigById(config.id), same(config));
  });

  test('failed deletion rolls back the configuration', () async {
    final config = provider.allConfigs.first;
    storage.eventTypeConfigSaveError = StateError('disk full');

    expect(await provider.deleteConfig(config.id), isFalse);
    expect(provider.getConfigById(config.id), same(config));
  });

  test('failed restore keeps the configuration deleted', () async {
    final config = provider.allConfigs.first;
    expect(await provider.deleteConfig(config.id), isTrue);
    storage.eventTypeConfigSaveError = StateError('disk full');

    expect(await provider.restoreConfig(config), isFalse);
    expect(provider.getConfigById(config.id), isNull);
  });

  test('reset can be undone without losing edited configurations', () async {
    final first = provider.allConfigs.first;
    expect(await provider.updateConfig(first.copyWith(name: 'Renamed')), isTrue);
    final previous = List.of(provider.allConfigs);

    expect(await provider.restoreDefaults(), isTrue);
    expect(provider.getConfigById(first.id)!.name, isNot('Renamed'));
    expect(await provider.restoreConfigurations(previous), isTrue);
    expect(provider.getConfigById(first.id)!.name, 'Renamed');
    expect(
      storage.savedEventTypeConfigs.any((item) => item.name == 'Renamed'),
      isTrue,
    );
  });
}
