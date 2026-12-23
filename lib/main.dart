// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;

import 'app_bootstrap.dart';
import 'config/theme.dart';
import 'core/back_button_focus_guard.dart';
import 'core/error_boundary.dart';
import 'core/global_exception_manager.dart';
import 'core/license_catalog.dart';
import 'core/navigation.dart';
import 'l10n/app_localizations.dart';
import 'screen/onboarding/onboarding_screen.dart';
import 'services/notification_service.dart';
import 'services/security/backup_passphrase_policy.dart';
import 'services/security/secure_data_cipher.dart';
import 'services/storage/backup/backup_manager.dart';
import 'services/storage/engine/storage_engine.dart';
import 'services/storage/file_storage_service.dart';
import 'widgets/app_text_form_field.dart';
import 'widgets/backup_restore_picker.dart';
import 'services/storage/storage_recovery_exception.dart';
import 'utils/logging.dart';
import 'utils/notification_service_v2.dart';
import 'utils/temporary_file_cleanup.dart';
import 'widgets/dispose_on_unmount.dart';

/// Registers the SIL Open Font License shipped in assets/fonts/OFL.txt so the
/// in-app license page shows the terms of the bundled font families too.
void _registerBundledLicenses() {
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(bundledFontFamilies, text);
  });
}

void _setSystemUI() {
  final brightness =
      WidgetsBinding.instance.platformDispatcher.platformBrightness;
  final isLight = brightness == Brightness.light;
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: isLight
          ? const Color(0xFFF8F9FA)
          : const Color(0xFF09090B),
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: isLight
          ? Brightness.dark
          : Brightness.light,
    ),
  );
}

Future<String?> _requestRecoveryPassphrase(BuildContext context) {
  final controller = TextEditingController();
  final formKey = GlobalKey<FormState>();
  return showDialog<String>(
    context: context,
    builder: (dialogContext) {
      final l10n = AppLocalizations.of(dialogContext);
      return DisposeOnUnmount(
        onDispose: controller.dispose,
        child: AlertDialog(
          title: Text(l10n.backupPassphraseTitle),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.backupPassphraseRestoreHelp),
                const SizedBox(height: 12),
                AppTextFormField(
                  controller: controller,
                  autofocus: true,
                  obscureText: true,
                  autofillHints: const [AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: l10n.backupPassphraseField,
                  ),
                  validator: (value) =>
                      BackupPassphrasePolicy.isProvidedForRestore(value)
                      ? null
                      : l10n.backupPassphraseRequired,
                  onFieldSubmitted: (_) {
                    if (formKey.currentState?.validate() ?? false) {
                      Navigator.pop(dialogContext, controller.text);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(dialogContext, controller.text);
                }
              },
              child: Text(l10n.continueLabel),
            ),
          ],
        ),
      );
    },
  );
}

Future<bool> _restoreSelectedInternalBackup(
  BackupManager backupManager,
  String path,
) async {
  await backupManager.restoreFromZip(path);
  return true;
}

Future<void> _restoreFromStartup(BuildContext context, AppLogger log) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(AppLocalizations.of(dialogContext).restoreEncryptedBackup),
      content: Text(l10n.restoreReplaceWarning),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(AppLocalizations.of(dialogContext).cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(l10n.continueLabel),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  try {
    final engine = StorageEngine();
    try {
      // Startup recovery may be offered after settings failed to load even
      // though the device key is still available. Initialize the cipher before
      // BackupManager inspects a same-device encrypted backup.
      await engine.init();
    } on SecureDataKeyUnavailableException {
      // A portable backup can recover the key when protected data exists but
      // the platform secure-store entry is unavailable.
      await engine.prepareRecovery();
    } on StorageRecoveryRequiredException {
      // Migration/authentication failures must still allow a portable backup
      // to replace damaged files instead of trapping recovery behind init().
      await engine.prepareRecovery();
    }
    if (!engine.isEncryptionReady) {
      // A damaged document or marker is not a lost key. Load the existing key
      // so same-device internal backups remain selectable.
      try {
        await engine.loadRecoveryEncryptionKey();
      } on Object {
        // Missing key: only a portable backup can recover.
      }
    }
    final backupManager = BackupManager(engine);
    final internalBackups = engine.isEncryptionReady
        ? await backupManager.listInternalBackups()
        : <InternalBackup>[];
    if (!context.mounted) return;
    final selection = await showBackupRestorePicker(
      context,
      internalBackups: internalBackups,
      loadPreview: backupManager.previewBackup,
    );
    if (selection == null || !context.mounted) return;

    final restored = selection.isExternal
        ? await backupManager.restoreFromFile(
            requestPassphrase: () => _requestRecoveryPassphrase(context),
            confirmRestore: (path, preview) async {
              final sizeBytes = await File(path).length();
              if (!context.mounted) return false;
              return showBackupFileRestoreConfirmation(
                context,
                fileName: p.basename(path),
                sizeBytes: sizeBytes,
                preview: preview,
              );
            },
          )
        : await _restoreSelectedInternalBackup(backupManager, selection.path!);
    if (!restored || !context.mounted) return;
    await _startFullApp(log, engine: engine);
  } catch (error, stack) {
    GlobalExceptionManager.instance.record(
      error,
      stack,
      source: GlobalErrorSource.startup,
      showBanner: false,
    );
    log.error(
      'Portable backup recovery from startup screen failed',
      category: LogCategory.backup,
    );
    if (context.mounted) showErrorDialog(l10n.restoreFailed);
  }
}

Future<void> _startFullApp(AppLogger log, {StorageEngine? engine}) async {
  try {
    final app = await AppBootstrap.build(
      // Reuse the engine that already decided whether onboarding is needed.
      // The engine init is idempotent, so AppBootstrap does not scan twice.
      injectedStorage: engine == null
          ? null
          : FileStorageService(engine: engine),
    );
    _setSystemUI();
    runApp(app);
  } catch (error, stack) {
    GlobalExceptionManager.instance.record(
      error,
      stack,
      source: GlobalErrorSource.startup,
      showBanner: false,
    );
    log.error('AppBootstrap failed', category: LogCategory.lifecycle);
    runApp(
      _StartupFailureApp(
        onRetry: () => _startFullApp(log),
        canRecoverBackup:
            error is SecureDataKeyUnavailableException ||
            error is StorageRecoveryRequiredException,
        requiresPortableBackup: error is SecureDataKeyUnavailableException,
        onRestoreBackup: (context) => _restoreFromStartup(context, log),
      ),
    );
  }
}

void main() {
  final exceptionManager = GlobalExceptionManager.instance;
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    _registerBundledLicenses();
    // Before runApp: WidgetsApp registers its own observer later, and the
    // first back press with a focused field must dismiss the field, not the
    // screen.
    WidgetsBinding.instance.addObserver(const BackButtonFocusGuard());
    exceptionManager.install();
    WidgetsBinding.instance.addObserver(_ErrorLogFlushObserver());
    final log = AppLogger();
    await log.init();
    await cleanupAbandonedTemporaryExports();
    log.info('=== SGI App Started ===');
    log.info(
      'Platform: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
      category: LogCategory.system,
    );

    // Notification channels are created before settings are loaded. Use the
    // device language as the initial guess so an English phone does not get
    // Spanish channel labels; Settings will refresh them if it differs.
    Intl.defaultLocale = WidgetsBinding.instance.platformDispatcher.locale
        .toLanguageTag();

    try {
      await NotificationService.init();
      log.info(
        'NotificationService initialized',
        category: LogCategory.notification,
      );
    } catch (error, stack) {
      // Notifications are optional. A missing platform service must not stop
      // storage, the lock screen or the rest of the app from opening.
      log.error(
        'NotificationService initialization failed',
        category: LogCategory.notification,
        error: error,
        stack: stack,
      );
    }

    StorageEngine? startupEngine;
    var needsOnboarding = false;
    var hasPreviousStorage = false;
    try {
      startupEngine = StorageEngine();
      await startupEngine.init();
      needsOnboarding = await OnboardingScreen.isNeeded(engine: startupEngine);
      if (needsOnboarding) {
        hasPreviousStorage = await startupEngine.hasStoredData();
      }
    } catch (error, stack) {
      // A missing key or damaged store must not stop before the recovery
      // screen exists. Drop the half-initialized engine and let
      // `_startFullApp` surface the failure UI, which can restore a backup.
      exceptionManager.record(
        error,
        stack,
        source: GlobalErrorSource.startup,
        showBanner: false,
      );
      log.error(
        'Startup storage check failed; opening recovery',
        category: LogCategory.lifecycle,
        error: error,
        stack: stack,
      );
      startupEngine = null;
    }
    log.info(
      'Onboarding needed: $needsOnboarding (previous storage: $hasPreviousStorage)',
      category: LogCategory.lifecycle,
    );

    _setSystemUI();

    if (needsOnboarding) {
      runApp(
        MaterialApp(
          navigatorKey: onboardingNavigatorKey,
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: BrainTheme.lightTheme,
          darkTheme: BrainTheme.darkTheme,
          themeMode: ThemeMode.dark,
          builder: (context, child) => NotificationHost(
            child: ErrorBoundary(child: child ?? const SizedBox.shrink()),
          ),
          home: OnboardingScreen(
            storageEngine: startupEngine,
            hasPreviousStorage: hasPreviousStorage,
            onComplete: () async {
              log.info(
                'Onboarding completed, starting full app',
                category: LogCategory.lifecycle,
              );
              await _startFullApp(log, engine: startupEngine);
            },
          ),
        ),
      );
    } else {
      log.info('Starting full app directly', category: LogCategory.lifecycle);
      await _startFullApp(log, engine: startupEngine);
    }
  }, exceptionManager.handleZoneError);
}

/// Flushes the readable debug log sink as soon as the app leaves the
/// foreground. The critical-error report itself stays in memory.
class _ErrorLogFlushObserver with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(AppLogger().flushPersistedErrors());
    }
  }
}

class _StartupFailureApp extends StatelessWidget {
  final Future<void> Function() onRetry;
  final bool canRecoverBackup;
  final bool requiresPortableBackup;
  final Future<void> Function(BuildContext context) onRestoreBackup;

  const _StartupFailureApp({
    required this.onRetry,
    required this.canRecoverBackup,
    required this.requiresPortableBackup,
    required this.onRestoreBackup,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: startupNavigatorKey,
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: BrainTheme.lightTheme,
      darkTheme: BrainTheme.darkTheme,
      themeMode: ThemeMode.dark,
      builder: (context, child) => NotificationHost(
        child: ErrorBoundary(child: child ?? const SizedBox.shrink()),
      ),
      home: _StartupFailureScreen(
        onRetry: onRetry,
        canRecoverBackup: canRecoverBackup,
        requiresPortableBackup: requiresPortableBackup,
        onRestoreBackup: onRestoreBackup,
      ),
    );
  }
}

class _StartupFailureScreen extends StatelessWidget {
  final Future<void> Function() onRetry;
  final bool canRecoverBackup;
  final bool requiresPortableBackup;
  final Future<void> Function(BuildContext context) onRestoreBackup;

  const _StartupFailureScreen({
    required this.onRetry,
    required this.canRecoverBackup,
    required this.requiresPortableBackup,
    required this.onRestoreBackup,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.cloud_off_rounded,
                    size: 58,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    l10n.loadErrorTitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    canRecoverBackup
                        ? requiresPortableBackup
                              ? l10n.missingLocalEncryptionKey
                              : l10n.storageRecoveryRequired
                        : l10n.loadErrorBody,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () {
                      onRetry();
                    },
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(l10n.loadErrorRetry),
                  ),
                  if (canRecoverBackup) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => onRestoreBackup(context),
                      icon: const Icon(Icons.restore_rounded),
                      label: Text(l10n.restoreEncryptedBackup),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
