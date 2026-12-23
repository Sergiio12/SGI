// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/design/typography.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/services/app_control_service.dart';
import 'package:second_brain/services/data_source_settings.dart';
import 'package:second_brain/services/notification_service.dart';
import 'package:second_brain/services/storage/settings_storage.dart';
import 'package:second_brain/services/storage/storage_config.dart';
import 'package:second_brain/services/storage/storage_recovery_exception.dart';
import 'package:second_brain/utils/format_prefs.dart';
import '../helpers/in_memory_storage_engine.dart';
import '../helpers/memory_secure_value_store.dart';
import 'package:second_brain/services/security/pin_credential_hasher.dart';
import 'package:second_brain/services/security/secure_value_store.dart';

SettingsProvider _createTestProvider({
  InMemoryStorageEngine? engine,
  SecureValueStore? secureStore,
  DateTime Function()? clock,
}) {
  TestWidgetsFlutterBinding.ensureInitialized();
  final e = engine ?? InMemoryStorageEngine();
  final settings = SettingsStorage(e);
  return SettingsProvider(
    storage: settings,
    secureStore: secureStore ?? MemorySecureValueStore(),
    clock: clock,
  );
}

/// Storage engine that can be told to reject every write, to reproduce a
/// device that runs out of space or loses the encrypted settings file.
class _FailingSettingsEngine extends InMemoryStorageEngine {
  bool failWrites = false;

  @override
  Future<void> writeString(String relativePath, String content) async {
    if (failWrites) {
      throw const FileSystemException('disk is full');
    }
    await super.writeString(relativePath, content);
  }
}

/// Storage engine whose writes never complete, like a filesystem that blocks
/// while the app is starting.
class _HangingSettingsEngine extends InMemoryStorageEngine {
  bool hangWrites = false;

  @override
  Future<void> writeString(String relativePath, String content) {
    if (hangWrites) return Completer<void>().future;
    return super.writeString(relativePath, content);
  }
}

void main() {
  group('SettingsProvider', () {
    late SettingsProvider provider;

    setUp(() async {
      provider = _createTestProvider();
      await provider.load();
    });

    test('loads with defaults', () {
      expect(provider.themeMode, ThemeMode.dark);
      expect(provider.accentColor, const Color(0xFF9D4EDD));
      expect(provider.compactMode, false);
      expect(provider.reduceMotion, false);
      expect(provider.fontScale, 1.0);

      expect(provider.hapticFeedback, true);
      expect(provider.notificationsEnabled, true);
      expect(provider.biometricLockEnabled, false);
      expect(provider.pinLockEnabled, false);
      expect(provider.lockTimeoutMinutes, 1);
      expect(provider.secureScreen, false);
      expect(provider.pinHash, null);
      expect(provider.languageCode, 'es');
      expect(
        provider.dashboardSectionOrder,
        AppearanceSettings.defaultDashboardSectionOrder,
      );
      expect(provider.dataSources.media, MediaApiSource.builtIn);
      expect(provider.dataSources.books, BooksApiSource.openLibrary);
      expect(provider.dataSources.places, PlacesApiSource.nominatim);
      expect(provider.dataSources.photos, DataSourceConfig.defaultPhotos);
      expect(DataSources.current.media, MediaApiSource.builtIn);
    });

    test('secure screen is opt-in and legacy defaults migrate to off', () async {
      final engine = InMemoryStorageEngine();
      const settingsPath =
          '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}';
      await engine.writeString(
        settingsPath,
        jsonEncode({'secure_screen': true, 'theme_mode': 'dark'}),
      );
      final legacy = _createTestProvider(engine: engine);
      addTearDown(legacy.dispose);
      await legacy.load();
      expect(legacy.secureScreen, isFalse);
      await legacy.flush();

      final reloaded = _createTestProvider(engine: engine);
      addTearDown(reloaded.dispose);
      await reloaded.load();
      expect(reloaded.secureScreen, isFalse);

      await reloaded.setSecureScreen(true);
      await reloaded.flush();
      final optedIn = _createTestProvider(engine: engine);
      addTearDown(optedIn.dispose);
      await optedIn.load();
      expect(optedIn.secureScreen, isTrue);
    });

    test('does not clear settings when persisted JSON is malformed', () async {
      final engine = InMemoryStorageEngine();
      const settingsPath =
          '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}';
      await engine.writeString(settingsPath, '{malformed');
      final guardedProvider = _createTestProvider(engine: engine);

      await expectLater(
        guardedProvider.load(),
        throwsA(isA<StorageRecoveryRequiredException>()),
      );
      expect(await engine.readString(settingsPath), '{malformed');
    });

    test(
      'requires backup recovery if enabled app lock loses its verifier',
      () async {
        final engine = InMemoryStorageEngine();
        const settingsPath =
            '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}';
        await engine.writeString(
          settingsPath,
          jsonEncode({'pin_lock_enabled': true}),
        );
        final secureStore = MemorySecureValueStore();
        final guardedProvider = _createTestProvider(
          engine: engine,
          secureStore: secureStore,
        );

        await expectLater(
          guardedProvider.load(),
          throwsA(isA<StorageRecoveryRequiredException>()),
        );
      },
    );

    test(
      'requires recovery if enabled app lock has a malformed verifier',
      () async {
        final engine = InMemoryStorageEngine();
        const settingsPath =
            '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}';
        await engine.writeString(
          settingsPath,
          jsonEncode({'pin_lock_enabled': true}),
        );
        final secureStore = MemorySecureValueStore();
        await secureStore.write('sgi.app-lock.pin-hash.v1', 'malformed');
        final guardedProvider = _createTestProvider(
          engine: engine,
          secureStore: secureStore,
        );

        await expectLater(
          guardedProvider.load(),
          throwsA(isA<StorageRecoveryRequiredException>()),
        );
      },
    );

    test(
      'requires recovery when settings disappear but PIN verifier remains',
      () async {
        final secureStore = MemorySecureValueStore();
        await secureStore.write(
          'sgi.app-lock.pin-hash.v1',
          'orphaned verifier',
        );
        final guardedProvider = _createTestProvider(secureStore: secureStore);

        await expectLater(
          guardedProvider.load(),
          throwsA(isA<StorageRecoveryRequiredException>()),
        );
        expect(
          await secureStore.read('sgi.app-lock.pin-hash.v1'),
          'orphaned verifier',
        );
      },
    );

    test(
      'deletes an orphan verifier when persisted lock is disabled',
      () async {
        final engine = InMemoryStorageEngine();
        const settingsPath =
            '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}';
        await engine.writeString(
          settingsPath,
          jsonEncode({'pin_lock_enabled': false, 'theme_mode': 'light'}),
        );
        final secureStore = MemorySecureValueStore();
        await secureStore.write(
          'sgi.app-lock.pin-hash.v1',
          'orphaned verifier',
        );
        final guardedProvider = _createTestProvider(
          engine: engine,
          secureStore: secureStore,
        );

        await guardedProvider.load();

        expect(guardedProvider.pinLockEnabled, isFalse);
        expect(await secureStore.read('sgi.app-lock.pin-hash.v1'), isNull);
      },
    );

    test('setThemeMode updates themeMode', () async {
      await provider.setThemeMode(ThemeMode.light);
      expect(provider.themeMode, ThemeMode.light);

      await provider.setThemeMode(ThemeMode.system);
      expect(provider.themeMode, ThemeMode.system);
    });

    test(
      'theme changes survive reload after the settings queue is flushed',
      () async {
        final engine = InMemoryStorageEngine();
        final first = _createTestProvider(engine: engine);
        addTearDown(first.dispose);
        await first.load();
        await first.setThemeMode(ThemeMode.light);
        await first.flush();

        final second = _createTestProvider(engine: engine);
        addTearDown(second.dispose);
        await second.load();

        expect(second.themeMode, ThemeMode.light);
      },
    );

    test('setAccentColor updates accentColor', () async {
      await provider.setAccentColor(const Color(0xFF3B82F6));
      expect(provider.accentColor, const Color(0xFF3B82F6));
    });

    test('setCompactMode updates compactMode', () async {
      await provider.setCompactMode(true);
      expect(provider.compactMode, true);

      await provider.setCompactMode(false);
      expect(provider.compactMode, false);
    });

    test('setReduceMotion updates reduceMotion', () async {
      await provider.setReduceMotion(true);
      expect(provider.reduceMotion, true);
    });

    test('setFontScale updates fontScale', () async {
      await provider.setFontScale(1.2);
      expect(provider.fontScale, 1.2);
    });

    test('notifications settings', () async {
      await provider.setNotificationsEnabled(false);
      expect(provider.notificationsEnabled, false);

      await provider.setNotificationsEnabled(true);
      expect(provider.notificationsEnabled, true);
    });

    test('rescheduleNotifications runs the notification hook', () {
      var calls = 0;
      provider.onNotificationSettingsChanged = () => calls++;

      provider.rescheduleNotifications();

      expect(calls, 1);
    });

    test(
      'following the device zone records it for future device changes',
      () async {
        final engine = InMemoryStorageEngine();
        final scoped = _createTestProvider(engine: engine);
        await scoped.load();

        await scoped.setTimezone('Europe/Madrid', followDevice: true);
        await scoped.flush();

        final raw = await engine.readString(
          '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}',
        );
        final saved = jsonDecode(raw!) as Map<String, dynamic>;
        expect(saved['timezone'], 'Europe/Madrid');
        expect(saved['last_device_timezone'], 'Europe/Madrid');
        expect(saved['timezone_follows_device'], isTrue);

        await scoped.setTimezone('Europe/London');
        await scoped.flush();
        final explicitRaw = await engine.readString(
          '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}',
        );
        final explicit = jsonDecode(explicitRaw!) as Map<String, dynamic>;
        expect(explicit['timezone'], 'Europe/London');
        expect(explicit['timezone_follows_device'], isFalse);

        scoped.dispose();
      },
    );

    test('the loading-screen sync replaces the UTC fallback', () async {
      const timezoneChannel = MethodChannel('flutter_timezone');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(timezoneChannel, (call) async {
        if (call.method == 'getLocalTimezone') return 'Europe/Madrid';
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(timezoneChannel, null),
      );

      final engine = InMemoryStorageEngine();
      final scoped = _createTestProvider(engine: engine);
      addTearDown(scoped.dispose);
      await scoped.load();

      // load() keeps the UTC fallback because it must not query the platform
      // channel before the first frame.
      expect(scoped.timezone, 'UTC');

      // _loadSecondaryData calls this before configuring notifications.
      await scoped.syncDeviceTimezone();
      expect(scoped.timezone, 'Europe/Madrid');

      await scoped.flush();
      final persisted = SettingsStorage(engine);
      await persisted.load();
      expect(persisted.getString('timezone'), 'Europe/Madrid');
      expect(persisted.getBool('timezone_follows_device'), isTrue);
    });

    test('biometric lock settings', () async {
      final hash = await PinCredentialHasher.hash('1234');
      await provider.setPinLockEnabled(
        value: true,
        pinHash: hash,
        pinLength: 4,
      );
      await provider.setBiometricLockEnabled(true);
      expect(provider.biometricLockEnabled, true);
    });

    test('a biometric-only record is normalized to PIN fallback', () async {
      final engine = InMemoryStorageEngine();
      final storage = SettingsStorage(engine);
      await storage.setBool('biometric_lock_enabled', true);
      final isolated = _createTestProvider(engine: engine);
      addTearDown(isolated.dispose);

      await isolated.load();
      expect(isolated.biometricLockEnabled, isFalse);
      await isolated.flush();

      final persisted = SettingsStorage(engine);
      await persisted.load();
      expect(persisted.getBool('biometric_lock_enabled'), isFalse);
    });

    test('biometric unlock is refused while there is no PIN', () async {
      expect(provider.biometricLockEnabled, false);
      await expectLater(
        provider.setBiometricLockEnabled(true),
        throwsA(isA<StateError>()),
      );
      expect(provider.biometricLockEnabled, false);
    });

    test('removing the PIN also removes biometric unlock', () async {
      final hash = await PinCredentialHasher.hash('1234');
      await provider.setPinLockEnabled(
        value: true,
        pinHash: hash,
        pinLength: 4,
      );
      await provider.setBiometricLockEnabled(true);
      expect(provider.biometricLockEnabled, true);

      await provider.setPinLockEnabled(value: false);

      expect(provider.pinLockEnabled, false);
      expect(provider.biometricLockEnabled, false);
    });

    test('pin lock settings', () async {
      await provider.setPinLockEnabled(
        value: true,
        pinHash: '1234',
        pinLength: 4,
      );
      expect(provider.pinLockEnabled, true);
      expect(provider.pinHash, '1234');
      expect(provider.pinLength, 4);
    });

    test(
      'a failed enable leaves the lock off and removes the new verifier',
      () async {
        final engine = _FailingSettingsEngine();
        final secureStore = MemorySecureValueStore();
        final isolated = _createTestProvider(
          engine: engine,
          secureStore: secureStore,
        );
        await isolated.load();
        engine.failWrites = true;

        await expectLater(
          isolated.setPinLockEnabled(
            value: true,
            pinHash: 'new-digest',
            pinLength: 4,
          ),
          throwsStateError,
        );

        expect(isolated.pinLockEnabled, isFalse);
        expect(isolated.pinHash, isNull);
        expect(await secureStore.read('sgi.app-lock.pin-hash.v1'), isNull);
      },
    );

    test('moves legacy PIN hash into platform secure storage', () async {
      final engine = InMemoryStorageEngine();
      final legacyHash = List.filled(64, 'a').join();
      final legacyStorage = SettingsStorage(engine);
      await legacyStorage.setString('pin_hash', legacyHash);
      await legacyStorage.setBool('pin_lock_enabled', true);
      final secureStore = MemorySecureValueStore();
      final migrated = _createTestProvider(
        engine: engine,
        secureStore: secureStore,
      );

      await migrated.load();
      await migrated.flush();
      final reloadedSettings = SettingsStorage(engine);
      await reloadedSettings.load();

      expect(migrated.pinHash, legacyHash);
      expect(await secureStore.read('sgi.app-lock.pin-hash.v1'), legacyHash);
      expect(reloadedSettings.getString('pin_hash'), isNull);
    });

    test(
      'PIN hash is not written to settings and is deleted when lock is removed',
      () async {
        final engine = InMemoryStorageEngine();
        final secureStore = MemorySecureValueStore();
        final isolated = _createTestProvider(
          engine: engine,
          secureStore: secureStore,
        );
        await isolated.load();
        await isolated.setPinLockEnabled(
          value: true,
          pinHash: 'new-digest',
          pinLength: 6,
        );
        await isolated.flush();

        final persistedSettings = SettingsStorage(engine);
        await persistedSettings.load();
        expect(persistedSettings.getString('pin_hash'), isNull);
        expect(
          await secureStore.read('sgi.app-lock.pin-hash.v1'),
          'new-digest',
        );

        await isolated.setPinLockEnabled(value: false);
        await isolated.flush();
        expect(isolated.pinHash, isNull);
        expect(await secureStore.read('sgi.app-lock.pin-hash.v1'), isNull);
      },
    );

    test(
      'a failed settings write keeps the PIN verifier so the app never locks out',
      () async {
        final engine = _FailingSettingsEngine();
        final secureStore = MemorySecureValueStore();
        final isolated = _createTestProvider(
          engine: engine,
          secureStore: secureStore,
        );
        await isolated.load();
        await isolated.setPinLockEnabled(
          value: true,
          pinHash: 'new-digest',
          pinLength: 4,
        );
        await isolated.flush();

        engine.failWrites = true;
        await expectLater(
          isolated.setPinLockEnabled(value: false),
          throwsA(isA<StateError>()),
        );

        // The verifier survives: the next start finds a lock it can still open.
        expect(
          await secureStore.read('sgi.app-lock.pin-hash.v1'),
          'new-digest',
        );
        // The in-memory switch must stay on too, or the UI disables auto-lock
        // for this session while the stored flag still says enabled.
        expect(isolated.pinLockEnabled, isTrue);
      },
    );

    test('the lock flag is persisted before the verifier is deleted', () async {
      final engine = InMemoryStorageEngine();
      final secureStore = MemorySecureValueStore();
      final isolated = _createTestProvider(
        engine: engine,
        secureStore: secureStore,
      );
      await isolated.load();
      await isolated.setPinLockEnabled(
        value: true,
        pinHash: 'new-digest',
        pinLength: 4,
      );
      await isolated.flush();

      await isolated.setPinLockEnabled(value: false);

      final persisted = SettingsStorage(engine);
      await persisted.load();
      expect(persisted.getBool('pin_lock_enabled', defaultValue: true), false);
      expect(await secureStore.read('sgi.app-lock.pin-hash.v1'), isNull);
    });

    test('failed PIN attempts start a lockout and persist', () async {
      final engine = InMemoryStorageEngine();
      final first = _createTestProvider(engine: engine);
      addTearDown(first.dispose);
      await first.load();

      await first.registerFailedPinAttempt();
      await first.registerFailedPinAttempt();
      expect(first.pinBlockedUntil, isNull);
      await first.registerFailedPinAttempt();
      expect(first.pinBlockedUntil, isNotNull);
      await first.flush();

      final second = _createTestProvider(engine: engine);
      addTearDown(second.dispose);
      await second.load();
      expect(second.pinFailedAttempts, 3);
      expect(second.pinBlockedUntil, isNotNull);

      await second.clearPinFailures();
      expect(second.pinFailedAttempts, 0);
      expect(second.pinBlockedUntil, isNull);
    });

    test(
      'moving the clock forward does not shorten a persisted PIN lockout',
      () async {
        final engine = InMemoryStorageEngine();
        var now = DateTime.utc(2026, 12, 17, 12);
        final first = _createTestProvider(engine: engine, clock: () => now);
        addTearDown(first.dispose);
        await first.load();
        await first.registerFailedPinAttempt();
        await first.registerFailedPinAttempt();
        await first.registerFailedPinAttempt();
        expect(first.pinBlockedUntil, isNotNull);
        expect(first.pinLockoutRemaining, greaterThan(Duration.zero));

        // Force-quit and jump the device clock far past the stored deadline.
        now = now.add(const Duration(days: 30));
        final second = _createTestProvider(engine: engine, clock: () => now);
        addTearDown(second.dispose);
        await second.load();
        expect(second.pinBlockedUntil, isNotNull);
        expect(
          second.pinLockoutRemaining,
          greaterThan(const Duration(seconds: 4)),
        );

        await second.markPinLockoutServed();
        expect(second.pinLockoutRemaining, Duration.zero);
        expect(second.pinBlockedUntil, isNull);
      },
    );

    test('records a large forward clock jump for date-based purges', () async {
      final engine = InMemoryStorageEngine();
      var now = DateTime.utc(2026, 12, 17, 12);
      final first = _createTestProvider(engine: engine, clock: () => now);
      addTearDown(first.dispose);
      await first.load();
      expect(first.forwardClockJump, Duration.zero);
      await first.flush();

      now = now.add(const Duration(days: 40));
      final second = _createTestProvider(engine: engine, clock: () => now);
      addTearDown(second.dispose);
      await second.load();
      expect(second.forwardClockJump, greaterThan(const Duration(days: 39)));
      expect(
        second.consumeForwardClockJump(),
        greaterThan(const Duration(days: 39)),
      );
      expect(second.forwardClockJump, Duration.zero);
    });

    test('resetToDefaults clears persisted recent searches', () async {
      final engine = InMemoryStorageEngine();
      final first = _createTestProvider(engine: engine);
      addTearDown(first.dispose);
      await first.load();
      await first.setRecentSearches(['private query', 'plan']);
      await first.flush();
      expect(first.recentSearches, ['private query', 'plan']);

      await first.resetToDefaults();

      expect(first.recentSearches, isEmpty);
      final second = _createTestProvider(engine: engine);
      addTearDown(second.dispose);
      await second.load();
      expect(second.recentSearches, isEmpty);
    });

    test('official channel rejects an invalid URL', () async {
      await expectLater(
        provider.setOfficialChannelBaseUrl('http://example.com/channel'),
        throwsArgumentError,
      );
    });

    test('lock timeout settings', () async {
      await provider.setLockTimeoutMinutes(5);
      expect(provider.lockTimeoutMinutes, 5);
    });

    test('haptic feedback settings', () async {
      await provider.setHapticFeedback(false);
      expect(provider.hapticFeedback, false);

      await provider.setHapticFeedback(true);
      expect(provider.hapticFeedback, true);
    });

    test(
      'changing the language re-derives the untouched notification text',
      () async {
        // The default templates are resolved from the ARB once and stored as
        // plain text. Without retranslation, picking English left every reminder
        // in Spanish for good.
        final provider = _createTestProvider();
        await provider.load();
        final spanish = provider.notificationContent;

        await provider.setLocale(const Locale('en'));
        final english = provider.notificationContent;

        expect(provider.languageCode, 'en');
        expect(english.customTitle, isNot(spanish.customTitle));
        expect(english.dailyBodyNoTasks, isNot(spanish.dailyBodyNoTasks));
        // Icons are language neutral.
        expect(english.customIcon, spanish.customIcon);

        provider.dispose();
      },
    );

    test('custom notification text survives a language change', () async {
      final provider = _createTestProvider();
      await provider.load();

      await provider.setNotificationContent(
        provider.notificationContent.copyWith(customTitle: 'Mi titulo propio'),
      );
      await provider.setLocale(const Locale('en'));

      expect(provider.notificationContent.customTitle, 'Mi titulo propio');
      // The untouched ones still follow the new language.
      expect(
        provider.notificationContent.dailyBodyNoTasks,
        NotificationContentSettings.localizedFor(
          const Locale('en'),
        ).dailyBodyNoTasks,
      );

      provider.dispose();
    });

    test(
      'setting the same language twice does not touch the content',
      () async {
        final provider = _createTestProvider();
        await provider.load();
        await provider.setLocale(const Locale('en'));
        final before = provider.notificationContent;
        await provider.setLocale(const Locale('en'));

        expect(provider.notificationContent.customTitle, before.customTitle);
        expect(provider.notificationContent.dailyTitle, before.dailyTitle);

        provider.dispose();
      },
    );

    test('appearance settings reject values that cannot render', () async {
      // A family that is not bundled would fall back to the default anyway,
      // but the stored value has to match what is drawn.
      await provider.setFontFamily('Comic Sans');
      expect(provider.fontFamily, 'Inter');

      // NaN/Infinity survive neither a clamp nor a layout, so they reset to
      // the neutral value instead of propagating into the theme.
      await provider.setCornerRadius(double.nan);
      expect(provider.cornerRadius, 1.0);
      await provider.setAnimationSpeed(double.infinity);
      expect(provider.animationSpeed, 1.0);

      // Out of range values are clamped, not rejected.
      await provider.setCornerRadius(-5);
      expect(provider.cornerRadius, BrainTheme.cornerRadiusMin);
      await provider.setAnimationSpeed(99);
      expect(provider.animationSpeed, BrainTheme.animationSpeedMax);
    });

    test('dashboard visibility contains only implemented sections', () {
      final vis = provider.dashboardSectionVisibility;
      expect(vis.containsKey('quickActions'), isFalse);
      expect(vis.containsKey('todayBrief'), isFalse);
      expect(vis['calendar'], true);
      expect(vis['overdue'], true);
      expect(vis['recentNotes'], true);
      expect(vis.containsKey('alerts'), isFalse);
      expect(vis.containsKey('focus'), isFalse);
    });

    test('setDashboardSectionVisibility updates section', () async {
      expect(provider.isDashboardSectionVisible('calendar'), true);
      await provider.setDashboardSectionVisibility('calendar', false);
      expect(provider.isDashboardSectionVisible('calendar'), false);
    });

    test('dashboard section order is sanitized and persisted', () async {
      final engine = InMemoryStorageEngine();
      final edited = _createTestProvider(engine: engine);
      await edited.load();
      await edited.setDashboardSectionOrder([
        'calendar',
        'quickActions',
        'notASection',
        'calendar',
      ]);
      await edited.flush();

      final restored = _createTestProvider(engine: engine);
      await restored.load();
      final order = restored.dashboardSectionOrder;
      expect(order.take(2).toList(), ['calendar', 'moduleOverview']);
      expect(
        order.length,
        AppearanceSettings.defaultDashboardSectionOrder.length,
      );
      expect(
        order.toSet().length,
        AppearanceSettings.defaultDashboardSectionOrder.length,
      );
      expect(order, isNot(contains('notASection')));

      edited.dispose();
      restored.dispose();
    });

    test('dashboard visibility drops unsupported stored sections', () async {
      final engine = InMemoryStorageEngine();
      const settingsPath =
          '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}';
      await engine.writeString(
        settingsPath,
        jsonEncode({
          'dashboard_sections': jsonEncode({
            'calendar': false,
            'overdue': false,
            'alerts': false,
            'focus': false,
          }),
        }),
      );

      final restored = _createTestProvider(engine: engine);
      await restored.load();
      final vis = restored.dashboardSectionVisibility;

      expect(vis['calendar'], false);
      expect(vis['overdue'], false);
      expect(vis.containsKey('alerts'), isFalse);
      expect(vis.containsKey('focus'), isFalse);
      expect(vis.containsKey('quickActions'), isFalse);

      await restored.setDashboardSectionVisibility('focus', false);
      expect(restored.dashboardSectionVisibility.containsKey('focus'), isFalse);
    });

    test(
      'dashboard section order sanitizes stored ids and fills defaults',
      () async {
        final engine = InMemoryStorageEngine();
        const settingsPath =
            '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}';
        await engine.writeString(
          settingsPath,
          jsonEncode({
            'dashboard_section_order': jsonEncode([
              'recentNotes',
              'calendar',
              'calendar',
              'removedSection',
              42,
            ]),
          }),
        );

        final restored = _createTestProvider(engine: engine);
        await restored.load();

        final order = restored.dashboardSectionOrder;
        expect(order.take(2).toList(), ['recentNotes', 'calendar']);
        expect(
          order.length,
          AppearanceSettings.defaultDashboardSectionOrder.length,
        );
        expect(
          order.toSet().length,
          AppearanceSettings.defaultDashboardSectionOrder.length,
        );
        expect(order, isNot(contains('removedSection')));
      },
    );

    test('load clamps out-of-range values', () async {
      await provider.load();
      expect(provider.fontScale, inInclusiveRange(0.8, 1.15));
      expect(provider.defaultReminderMinutes, inInclusiveRange(5, 1440));
      expect(provider.pinLength, inInclusiveRange(4, 6));
      expect(provider.lockTimeoutMinutes, inInclusiveRange(0, 60));
    });

    test('a failed reset keeps the PIN verifier on disk', () async {
      final engine = _FailingSettingsEngine();
      final secureStore = MemorySecureValueStore();
      final isolated = _createTestProvider(
        engine: engine,
        secureStore: secureStore,
      );
      addTearDown(isolated.dispose);
      await isolated.load();
      final hash = await PinCredentialHasher.hash('1234');
      await isolated.setPinLockEnabled(
        value: true,
        pinHash: hash,
        pinLength: 4,
      );

      engine.failWrites = true;
      await expectLater(
        isolated.resetToDefaults(),
        throwsA(isA<FileSystemException>()),
      );

      expect(
        await secureStore.read('sgi.app-lock.pin-hash.v1'),
        isNotNull,
        reason: 'the lock must not be left enabled without a verifier',
      );
    });

    test('resetToDefaults restores all settings', () async {
      await provider.setThemeMode(ThemeMode.light);
      await provider.setCompactMode(true);
      await provider.resetToDefaults();

      expect(provider.themeMode, ThemeMode.dark);
      expect(provider.compactMode, false);
    });

    test(
      'resetToDefaults clears remote control and changelog caches',
      () async {
        await provider.cacheAppControl(
          '{"cached":true}',
          serial: 9,
          checkedAt: DateTime.utc(2026, 12, 18, 10),
        );
        await provider.markAppControlChecked(DateTime.utc(2026, 12, 18, 11));
        await provider.markChangelogSeen(42);
        AppControlService.current.value = const RemoteAppControl(
          maintenance: true,
          maintenanceMessage: 'Maintenance',
          serial: 9,
        );

        await provider.resetToDefaults();

        expect(provider.appControlCache, isEmpty);
        expect(provider.lastAppControlSerial, 0);
        expect(provider.lastAppControlCheckAt, isNull);
        expect(provider.lastSeenChangelogBuild, 0);
        expect(AppControlService.current.value.maintenance, isFalse);
        expect(AppControlService.current.value.disabledModules, isEmpty);
      },
    );

    test('remote update announcement state survives a reload', () async {
      final engine = InMemoryStorageEngine();
      final first = _createTestProvider(engine: engine);
      await first.load();
      expect(first.appUpdateAlertsEnabled, isTrue);
      expect(first.lastSeenAppUpdateSha, isEmpty);
      expect(first.lastAppUpdateCheckAt, isNull);
      expect(first.lastAppUpdateSerial, 0);

      await first.setAppUpdateAlertsEnabled(false);
      await first.markAppUpdateSeen('abc123');
      final checkedAt = DateTime.utc(2026, 12, 1, 10, 30);
      await first.markAppUpdateChecked(checkedAt);
      await first.markAppUpdateSerial(4);
      await first.markAppUpdateSerial(2);
      await first.flush();
      first.dispose();

      final second = _createTestProvider(engine: engine);
      addTearDown(second.dispose);
      await second.load();

      expect(second.appUpdateAlertsEnabled, isFalse);
      expect(second.lastSeenAppUpdateSha, 'abc123');
      expect(second.lastAppUpdateCheckAt, checkedAt);
      expect(second.lastAppUpdateSerial, 4);
    });

    test('resetToDefaults enables update announcements again', () async {
      await provider.setAppUpdateAlertsEnabled(false);
      await provider.markAppUpdateSeen('abc123');
      await provider.markAppUpdateSerial(7);

      await provider.resetToDefaults();

      expect(provider.appUpdateAlertsEnabled, isTrue);
      expect(provider.lastSeenAppUpdateSha, isEmpty);
      expect(provider.lastAppUpdateCheckAt, isNull);
      expect(provider.lastAppUpdateSerial, 0);
    });

    test(
      'delivered and notified official notification ids survive a reload',
      () async {
        final engine = InMemoryStorageEngine();
        final first = _createTestProvider(engine: engine);
        await first.load();
        await first.markOfficialNotificationsDelivered(['a1', 'a2']);
        await first.markOfficialNotificationsNotified(['a1']);
        await first.flush();
        first.dispose();

        final second = _createTestProvider(engine: engine);
        addTearDown(second.dispose);
        await second.load();

        expect(
          second.officialNotificationDeliveredIds,
          containsAll(['a1', 'a2']),
        );
        expect(second.officialNotificationNotifiedIds, contains('a1'));
        expect(second.officialNotificationNotifiedIds, isNot(contains('a2')));
      },
    );

    test('load finishes while a pending settings write hangs', () async {
      final engine = _HangingSettingsEngine();
      await SettingsStorage(engine).setString('theme_mode', 'dark');
      engine.hangWrites = true;
      final isolated = _createTestProvider(engine: engine);
      addTearDown(isolated.dispose);

      await isolated.load().timeout(const Duration(seconds: 2));

      expect(isolated.isLoaded, isTrue);
    });

    test('flush persists pending writes', () async {
      final engine = InMemoryStorageEngine();
      final p1 = _createTestProvider(engine: engine);
      await p1.load();

      await p1.setThemeMode(ThemeMode.light);
      await p1.setCompactMode(true);
      await p1.flush();

      final p2 = _createTestProvider(engine: engine);
      await p2.load();

      expect(p2.themeMode, ThemeMode.light);
      expect(p2.compactMode, true);
    });

    test('portable backup timestamp round-trips and clears on reset', () async {
      final engine = InMemoryStorageEngine();
      final clock = DateTime.utc(2026, 12, 21, 10, 30);
      final first = _createTestProvider(engine: engine, clock: () => clock);
      await first.load();
      expect(first.lastPortableBackupAt, isNull);

      await first.markPortableBackupExported();
      expect(first.lastPortableBackupAt?.toUtc(), clock);
      await first.flush();
      first.dispose();

      final second = _createTestProvider(engine: engine);
      addTearDown(second.dispose);
      await second.load();
      expect(second.lastPortableBackupAt?.toUtc(), clock);

      await second.resetToDefaults();
      expect(second.lastPortableBackupAt, isNull);
    });

    test('portable backup reminder toggle persists across a reload', () async {
      final engine = InMemoryStorageEngine();
      final first = _createTestProvider(engine: engine);
      await first.load();
      expect(first.portableBackupReminderEnabled, isTrue);

      await first.setPortableBackupReminderEnabled(false);
      await first.flush();
      first.dispose();

      final second = _createTestProvider(engine: engine);
      addTearDown(second.dispose);
      await second.load();
      expect(second.portableBackupReminderEnabled, isFalse);
    });
  });

  group('SettingsProvider customization', () {
    late InMemoryStorageEngine engine;
    late SettingsProvider provider;

    setUp(() async {
      engine = InMemoryStorageEngine();
      provider = _createTestProvider(engine: engine);
      await provider.load();
      // load() persists its startup defaults in the background; drain them so
      // a test that seeds the same engine is not overwritten by that write.
      await provider.flush();
    });

    tearDown(() {
      BrainTheme.updateCornerRadius(1.0);
      BrainTheme.updateAnimationSpeed(1.0);
      BrainTheme.updateOledBlack(false);
      BrainTheme.updateReduceTransparency(false);
      BrainTypography.updateFontFamily(BrainTypography.defaultFontFamily);
      FormatPrefs.resetToDefaults();
      DataSources.reset();
    });

    test('loads the customization defaults', () {
      expect(provider.fontFamily, 'Inter');
      expect(provider.cornerRadius, 1.0);
      expect(provider.animationSpeed, 1.0);
      expect(provider.oledBlack, isFalse);
      expect(provider.reduceTransparency, isFalse);

      expect(provider.landingTabId, 'dashboard');
      expect(provider.sidebarWidth, 240);
      expect(provider.sidebarMainExpanded, isTrue);
      expect(provider.sidebarPlanningExpanded, isTrue);
      expect(provider.hiddenTabs, isEmpty);

      expect(provider.weekStart, DateTime.monday);
      expect(provider.dateFormat, 'dayFirst');
      expect(provider.timeFormat24h, isTrue);
      expect(provider.moneySymbolPosition, 'before');
      expect(provider.moneyDecimals, 2);

      expect(provider.shimmerEnabled, isTrue);
      expect(provider.toastDurationSeconds, 4);
      expect(
        provider.screenDefaults,
        BehaviorPreferences.defaultScreenDefaults,
      );
    });

    test('setters update the settings and the runtime holders', () async {
      await provider.setFontFamily('Roboto');
      await provider.setCornerRadius(0.5);
      await provider.setAnimationSpeed(2.0);
      await provider.setOledBlack(true);
      await provider.setReduceTransparency(true);
      await provider.setLandingTabId('tasks');
      await provider.setSidebarWidth(300);
      await provider.setSidebarMainExpanded(false);
      await provider.setSidebarPlanningExpanded(false);
      await provider.setHiddenTabs(['goals', 'diary']);
      await provider.setWeekStart(DateTime.sunday);
      await provider.setDateFormat('iso');
      await provider.setTimeFormat24h(false);
      await provider.setMoneySymbolPosition('after');
      await provider.setMoneyDecimals(0);
      await provider.setShimmerEnabled(false);
      await provider.setToastDurationSeconds(8);
      await provider.setScreenDefault('tasks_view', 'list');

      expect(provider.fontFamily, 'Roboto');
      expect(provider.cornerRadius, 0.5);
      expect(provider.animationSpeed, 2.0);
      expect(provider.oledBlack, isTrue);
      expect(provider.reduceTransparency, isTrue);
      expect(provider.landingTabId, 'tasks');
      expect(provider.sidebarWidth, 300);
      expect(provider.sidebarMainExpanded, isFalse);
      expect(provider.sidebarPlanningExpanded, isFalse);
      expect(provider.hiddenTabs, ['goals', 'diary']);
      expect(provider.weekStart, DateTime.sunday);
      expect(provider.dateFormat, 'iso');
      expect(provider.timeFormat24h, isFalse);
      expect(provider.moneySymbolPosition, 'after');
      expect(provider.moneyDecimals, 0);
      expect(provider.shimmerEnabled, isFalse);
      expect(provider.toastDurationSeconds, 8);
      expect(provider.screenDefault('tasks_view'), 'list');

      expect(BrainTypography.currentFontFamily, 'Roboto');
      expect(BrainTheme.cornerRadius, 0.5);
      expect(BrainTheme.animationSpeed, 2.0);
      expect(BrainTheme.oledBlack, isTrue);
      expect(BrainTheme.reduceTransparency, isTrue);
      expect(FormatPrefs.weekStart, DateTime.sunday);
      expect(FormatPrefs.dateFormat, 'iso');
      expect(FormatPrefs.timeFormat24h, isFalse);
      expect(FormatPrefs.moneySymbolPosition, 'after');
      expect(FormatPrefs.moneyDecimals, 0);
    });

    test('customization survives a reload', () async {
      await provider.setFontFamily('Lora');
      await provider.setCornerRadius(0.0);
      await provider.setAnimationSpeed(0.5);
      await provider.setOledBlack(true);
      await provider.setReduceTransparency(true);
      await provider.setLandingTabId('notes');
      await provider.setSidebarWidth(280);
      await provider.setHiddenTabs(['finance']);
      await provider.setWeekStart(DateTime.sunday);
      await provider.setDateFormat('monthFirst');
      await provider.setTimeFormat24h(false);
      await provider.setMoneySymbolPosition('after');
      await provider.setMoneyDecimals(3);
      await provider.setShimmerEnabled(false);
      await provider.setToastDurationSeconds(6);
      await provider.setScreenDefault('notes_view', 'grid');
      await provider.flush();

      final restored = _createTestProvider(engine: engine);
      addTearDown(restored.dispose);
      await restored.load();

      expect(restored.fontFamily, 'Lora');
      expect(restored.cornerRadius, 0.0);
      expect(restored.animationSpeed, 0.5);
      expect(restored.oledBlack, isTrue);
      expect(restored.reduceTransparency, isTrue);
      expect(restored.landingTabId, 'notes');
      expect(restored.sidebarWidth, 280);
      expect(restored.hiddenTabs, ['finance']);
      expect(restored.weekStart, DateTime.sunday);
      expect(restored.dateFormat, 'monthFirst');
      expect(restored.timeFormat24h, isFalse);
      expect(restored.moneySymbolPosition, 'after');
      expect(restored.moneyDecimals, 3);
      expect(restored.shimmerEnabled, isFalse);
      expect(restored.toastDurationSeconds, 6);
      expect(restored.screenDefault('notes_view'), 'grid');
      expect(restored.screenDefault('tasks_view'), 'agenda');

      provider.dispose();
    });

    test('calendar visibility choices survive a reload', () async {
      await provider.setShowTasksInCalendar(false);
      await provider.setShowProjectsInCalendar(false);
      await provider.flush();

      final restored = _createTestProvider(engine: engine);
      addTearDown(restored.dispose);
      await restored.load();

      expect(restored.preferences.showTasksInCalendar, isFalse);
      expect(restored.preferences.showProjectsInCalendar, isFalse);

      provider.dispose();
    });

    test(
      'data sources survive a reload and update the runtime config',
      () async {
        await provider.setMediaApiSource(MediaApiSource.tmdb);
        await provider.setBooksApiSource(BooksApiSource.googleBooks);
        await provider.setPlacesApiSource(PlacesApiSource.googlePlaces);
        await provider.setPhotosApiSource(PhotosApiSource.googleCustomSearch);
        await provider.setTmdbApiKey('  tmdb-key  ');
        await provider.setGoogleBooksApiKey('books-key');
        await provider.setGooglePlacesApiKey('places-key');
        await provider.setGoogleSearchApiKey('search-key');
        await provider.setGoogleSearchEngineId('engine-id');

        expect(DataSources.current.media, MediaApiSource.tmdb);
        expect(DataSources.current.tmdbApiKey, 'tmdb-key');
        expect(provider.dataSources.hasMissingCredentials, isFalse);
        await provider.flush();

        final restored = _createTestProvider(engine: engine);
        addTearDown(restored.dispose);
        await restored.load();

        expect(restored.dataSources.media, MediaApiSource.tmdb);
        expect(restored.dataSources.books, BooksApiSource.googleBooks);
        expect(restored.dataSources.places, PlacesApiSource.googlePlaces);
        expect(restored.dataSources.photos, PhotosApiSource.googleCustomSearch);
        expect(restored.dataSources.tmdbApiKey, 'tmdb-key');
        expect(restored.dataSources.googleBooksApiKey, 'books-key');
        expect(restored.dataSources.googlePlacesApiKey, 'places-key');
        expect(restored.dataSources.googleSearchApiKey, 'search-key');
        expect(restored.dataSources.googleSearchEngineId, 'engine-id');
        expect(DataSources.current.googlePlacesApiKey, 'places-key');

        provider.dispose();
      },
    );

    test('load sanitizes out-of-range and unknown values', () async {
      const settingsPath =
          '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}';
      await engine.writeString(
        settingsPath,
        jsonEncode({
          'font_family': 'Comic Sans MS',
          'corner_radius': 99,
          'animation_speed': 0,
          'oled_black': true,
          'reduce_transparency': true,
          'landing_tab_id': 'notATab',
          'sidebar_width': 10,
          'sidebar_main_expanded': false,
          'sidebar_planning_expanded': false,
          'hidden_tabs': jsonEncode(['goals', 'notATab']),
          'week_start': 9,
          'date_format': 'not-a-format',
          'time_format_24h': false,
          'money_symbol_position': 'middle',
          'money_decimals': 42,
          'shimmer_enabled': false,
          'toast_duration_seconds': 999,
          'screen_defaults': jsonEncode({'tasks_view': 'agenda', 'bogus': 'x'}),
        }),
      );

      final restored = _createTestProvider(engine: engine);
      addTearDown(restored.dispose);
      await restored.load();

      expect(restored.fontFamily, 'Inter');
      expect(restored.cornerRadius, 8.0);
      expect(restored.animationSpeed, 0.25);
      expect(restored.oledBlack, isTrue);
      expect(restored.reduceTransparency, isTrue);
      expect(restored.landingTabId, 'dashboard');
      expect(restored.sidebarWidth, 200);
      expect(restored.sidebarMainExpanded, isFalse);
      expect(restored.hiddenTabs, ['goals']);
      expect(restored.weekStart, DateTime.monday);
      expect(restored.dateFormat, 'dayFirst');
      expect(restored.timeFormat24h, isFalse);
      expect(restored.moneySymbolPosition, 'before');
      expect(restored.moneyDecimals, 4);
      expect(restored.shimmerEnabled, isFalse);
      expect(restored.toastDurationSeconds, 10);
      expect(restored.screenDefaults, {
        ...BehaviorPreferences.defaultScreenDefaults,
        'tasks_view': 'agenda',
      });
    });

    test('interface preferences round-trip across a reload', () async {
      final engine = InMemoryStorageEngine();
      final first = _createTestProvider(engine: engine);
      await first.load();
      await first.setNavbarLabelsMode('selected');
      await first.setResumeLastTab(true);
      await first.setLastTabId('gym');
      await first.setCollectionHeadersCollapsed(true);
      await first.flush();
      first.dispose();

      final restored = _createTestProvider(engine: engine);
      addTearDown(restored.dispose);
      await restored.load();

      expect(restored.navbarLabelsMode, 'selected');
      expect(restored.resumeLastTab, isTrue);
      expect(restored.lastTabId, 'gym');
      expect(restored.collectionHeadersCollapsed, isTrue);
    });

    test('resetToDefaults restores the customization settings', () async {
      await provider.setFontFamily('Poppins');
      await provider.setCornerRadius(0.0);
      await provider.setAnimationSpeed(3.0);
      await provider.setOledBlack(true);
      await provider.setReduceTransparency(true);
      await provider.setLandingTabId('goals');
      await provider.setSidebarWidth(320);
      await provider.setHiddenTabs(['notes']);
      await provider.setWeekStart(DateTime.saturday);
      await provider.setDateFormat('monthFirst');
      await provider.setTimeFormat24h(false);
      await provider.setMoneyDecimals(0);
      await provider.setShimmerEnabled(false);
      await provider.setToastDurationSeconds(9);
      await provider.setScreenDefault('diary_view', 'week');
      await provider.setNavbarLabelsMode('never');
      await provider.setResumeLastTab(true);
      await provider.setLastTabId('gym');
      await provider.setCollectionHeadersCollapsed(true);
      await provider.setMediaApiSource(MediaApiSource.tmdb);
      await provider.setTmdbApiKey('tmdb-key');

      await provider.resetToDefaults();

      expect(provider.fontFamily, 'Inter');
      expect(provider.cornerRadius, 1.0);
      expect(provider.animationSpeed, 1.0);
      expect(provider.oledBlack, isFalse);
      expect(provider.reduceTransparency, isFalse);
      expect(provider.landingTabId, 'dashboard');
      expect(provider.sidebarWidth, 240);
      expect(provider.hiddenTabs, isEmpty);
      expect(provider.weekStart, DateTime.monday);
      expect(provider.dateFormat, 'dayFirst');
      expect(provider.timeFormat24h, isTrue);
      expect(provider.moneyDecimals, 2);
      expect(provider.shimmerEnabled, isTrue);
      expect(provider.toastDurationSeconds, 4);
      expect(provider.navbarLabelsMode, 'always');
      expect(provider.resumeLastTab, isFalse);
      expect(provider.lastTabId, isEmpty);
      expect(provider.collectionHeadersCollapsed, isFalse);
      expect(
        provider.screenDefaults,
        BehaviorPreferences.defaultScreenDefaults,
      );
      expect(BrainTypography.currentFontFamily, 'Inter');
      expect(BrainTheme.cornerRadius, 1.0);
      expect(BrainTheme.oledBlack, isFalse);
      expect(FormatPrefs.weekStart, DateTime.monday);
      expect(provider.dataSources.media, MediaApiSource.builtIn);
      expect(provider.dataSources.tmdbApiKey, isEmpty);
      expect(DataSources.current.media, MediaApiSource.builtIn);
    });
  });
}
