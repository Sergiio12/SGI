// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../core/provenance.dart';
import '../providers/settings_provider.dart';
import '../services/platform/platform_channel.dart';
import '../services/repository_update_service.dart';
import '../services/update_policy_service.dart';
import '../utils/logging.dart';

/// Applies the signed update policy carried by the update manifest gist.
///
/// Mandatory updates block the app with a non-dismissible screen that directs
/// the user to the official installer. Optional and recommended updates show a
/// dismissible prompt. Local user data is never touched here, and the app never
/// attempts a silent APK install.
class UpdatePolicyGate extends StatefulWidget {
  final Widget child;
  final int? installedBuildOverride;
  final String? installedVersionOverride;
  final Future<UpdatePolicyState?> Function()? loadOverride;
  final Future<List<RequiredCommit>> Function()? requiredCommitsOverride;

  /// Overrides the 24-hour grace window (tests only).
  final Duration? gracePeriodOverride;

  /// Test hook; production follows the active target platform.
  final TargetPlatform? platformOverride;

  const UpdatePolicyGate({
    super.key,
    required this.child,
    this.installedBuildOverride,
    this.installedVersionOverride,
    this.loadOverride,
    this.requiredCommitsOverride,
    this.gracePeriodOverride,
    this.platformOverride,
  });

  @override
  State<UpdatePolicyGate> createState() => _UpdatePolicyGateState();
}

class _UpdatePolicyGateState extends State<UpdatePolicyGate>
    with WidgetsBindingObserver {
  UpdatePolicyState? _state;
  UpdateAction _action = UpdateAction.upToDate;
  List<RequiredCommit> _requiredCommits = const [];
  int _installedBuild = 0;
  String _installedVersion = '';
  bool _checking = false;
  int? _dismissedBuild;
  Timer? _updateDeadlineTimer;
  int? _pendingBuild;
  DateTime? _pendingSince;
  DateTime? _updateDeadline;
  bool _graceExpired = false;

  Duration get _gracePeriod =>
      widget.gracePeriodOverride ??
      UpdatePolicyService.pendingUpdateGracePeriod;

  /// The signed update manifest describes an Android APK. iOS and desktop
  /// builds use their own distribution channel, so the gate only applies on Android.
  bool get _isAndroid =>
      (widget.platformOverride ?? defaultTargetPlatform) ==
      TargetPlatform.android;

  bool _downloading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_check());
    });
  }

  @override
  void dispose() {
    _updateDeadlineTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_check());
    }
  }

  Future<void> _check() async {
    if (_checking || !mounted || !_isAndroid) return;
    _checking = true;
    try {
      final settings = widget.loadOverride == null
          ? context.read<SettingsProvider>()
          : null;
      var build = widget.installedBuildOverride ?? 0;
      var version = widget.installedVersionOverride ?? '';
      if (widget.installedBuildOverride == null ||
          widget.installedVersionOverride == null) {
        try {
          final info = await PackageInfo.fromPlatform();
          build = int.tryParse(info.buildNumber) ?? 0;
          version = info.version;
        } catch (_) {
          return;
        }
      }
      if (build <= 0) return;
      _installedBuild = build;
      _installedVersion = version;
      if (widget.loadOverride != null) {
        final state = await widget.loadOverride!();
        if (mounted) _applyState(state, settings);
      } else {
        final activeSettings = settings!;
        final cached = await UpdatePolicyService.loadCached(activeSettings);
        if (mounted && cached.manifest != null) {
          _applyState(cached, activeSettings);
        }
        final now = DateTime.now().toUtc();
        if (UpdatePolicyService.isCheckDue(
          activeSettings.lastUpdateManifestCheckAt,
          now,
        )) {
          final fresh = await UpdatePolicyService.refresh(
            activeSettings,
            now: now,
          );
          if (mounted) _applyState(fresh, activeSettings);
        } else if (mounted && cached.manifest == null) {
          _applyState(cached, activeSettings);
        }
      }
      final required = widget.requiredCommitsOverride != null
          ? await widget.requiredCommitsOverride!()
          : (widget.loadOverride == null
                ? await RepositoryUpdateService.fetchRequiredCommits(
                    installedCommit: BuildProvenance.commit,
                    installedBuild: _installedBuild,
                  )
                : const <RequiredCommit>[]);
      if (mounted) {
        setState(() => _requiredCommits = required);
      }
    } finally {
      _checking = false;
    }
  }

  void _applyState(UpdatePolicyState? state, SettingsProvider? settings) {
    if (!mounted || state == null) return;
    final manifest = state.manifest;
    final action = manifest == null
        ? UpdateAction.upToDate
        : UpdatePolicyService.decide(
            installedBuild: _installedBuild,
            installedVersion: _installedVersion,
            manifest: manifest,
          );
    setState(() {
      _state = state;
      _action = action;
      _syncPendingDeadline(manifest, action, settings);
    });
    final serial = state.serial;
    if (action == UpdateAction.mandatory &&
        serial != null &&
        settings != null) {
      unawaited(settings.markUpdateManifestSerial(serial));
    }
  }

  /// Tracks the 24-hour window for a pending update. The first time a build
  /// becomes pending its start timestamp is persisted, so restarting the app
  /// does not reset the deadline. When the window ends the gate switches to a
  /// non-dismissible blocking overlay.
  void _syncPendingDeadline(
    SignedUpdateManifest? manifest,
    UpdateAction action,
    SettingsProvider? settings,
  ) {
    _updateDeadlineTimer?.cancel();
    _updateDeadlineTimer = null;
    if (manifest == null || action == UpdateAction.upToDate) {
      _pendingBuild = null;
      _pendingSince = null;
      _updateDeadline = null;
      _graceExpired = false;
      return;
    }
    final now = DateTime.now().toUtc();
    final build = manifest.latestBuild;
    if (_pendingBuild != build) {
      _pendingBuild = build;
      final stored = settings?.pendingUpdateStartedAt(build);
      _pendingSince = stored ?? now;
      if (stored == null && settings != null) {
        unawaited(settings.markPendingUpdateStarted(build, now));
      }
      _updateDeadline = _pendingSince!.add(_gracePeriod);
    }
    _updateDeadline ??= _pendingSince?.add(_gracePeriod);
    _graceExpired = _updateDeadline != null && !now.isBefore(_updateDeadline!);
    if (!_graceExpired && _updateDeadline != null) {
      final remaining = _updateDeadline!.difference(now);
      _updateDeadlineTimer = Timer(
        remaining.isNegative ? Duration.zero : remaining,
        () {
          if (!mounted) return;
          setState(() => _graceExpired = true);
        },
      );
    }
  }

  Widget _overlayStack(Widget overlay, {Color barrier = Colors.black87}) {
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: ModalBarrier(dismissible: false, color: barrier),
        ),
        Positioned.fill(child: overlay),
      ],
    );
  }

  void _showDownloadError() {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).errorOccurred)),
    );
  }

  /// Downloads verify size, SHA-256, package, versionCode and signing
  /// certificate before opening the verified file with the system installer.
  Future<void> _downloadUpdate(SignedUpdateManifest manifest) async {
    if (_downloading || !_isAndroid) return;
    _downloading = true;
    try {
      final file = await UpdatePolicyService.downloadUpdate(
        manifest,
        verifyFile: Platform.isAndroid
            ? (file) => PlatformChannel.verifyUpdateApk(
                path: file.path,
                expectedPackage: manifest.packageName,
                expectedVersionCode: manifest.latestBuild,
                expectedSignerSha256: manifest.signerSha256,
                expectedSizeBytes: manifest.sizeBytes,
                expectedSha256: manifest.sha256,
              )
            : null,
      );
      final opened = await PlatformChannel.openDownloadedFile(file.path);
      if (!opened) _showDownloadError();
    } catch (error, stack) {
      AppLogger().warning(
        'UpdatePolicyGate: update download failed',
        category: LogCategory.network,
        zone: LogZone.sync,
        error: error,
        stack: stack,
      );
      _showDownloadError();
    } finally {
      _downloading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAndroid) return widget.child;
    final l10n = AppLocalizations.of(context);
    if (_requiredCommits.isNotEmpty) {
      final commit = _requiredCommits.first;
      final requiredManifest = _state?.manifest;
      final hasManifestUpdate =
          requiredManifest != null &&
          UpdatePolicyService.decide(
                installedBuild: _installedBuild,
                installedVersion: _installedVersion,
                manifest: requiredManifest,
              ) !=
              UpdateAction.upToDate;
      // Prioriza la señal firmada: un commit #MAJOR/#MINOR empujado antes de
      // publicar la release solo se convierte en bloqueo cuando el manifiesto
      // firmado ya anuncia una actualización disponible. Así un push no deja
      // usuarios atrapados indefinidamente esperando una release.
      if (hasManifestUpdate) {
        return _overlayStack(
          _UpdateDecisionOverlay(
            mandatory: true,
            titleOverride: l10n.requiredUpdateTitle,
            messageOverride: l10n.requiredUpdateCommitMessage(
              commit.tag,
              commit.subject,
            ),
            manifest: requiredManifest,
            installedVersion: _installedVersion,
            installedBuild: _installedBuild,
            onDownload: () => unawaited(_downloadUpdate(requiredManifest)),
            onLater: null,
          ),
        );
      }
    }
    final manifest = _state?.manifest;
    if (manifest == null || _action == UpdateAction.upToDate) {
      return widget.child;
    }
    if (_action == UpdateAction.mandatory) {
      return _overlayStack(
        _UpdateDecisionOverlay(
          mandatory: true,
          manifest: manifest,
          installedVersion: _installedVersion,
          installedBuild: _installedBuild,
          onDownload: () => unawaited(_downloadUpdate(manifest)),
          onLater: null,
        ),
      );
    }
    if (_graceExpired) {
      return _overlayStack(
        _UpdateDecisionOverlay(
          mandatory: true,
          messageOverride: l10n.updatePolicyGraceExpired,
          manifest: manifest,
          installedVersion: _installedVersion,
          installedBuild: _installedBuild,
          onDownload: () => unawaited(_downloadUpdate(manifest)),
          onLater: null,
        ),
      );
    }
    if (_dismissedBuild == manifest.latestBuild) return widget.child;
    final title = _action == UpdateAction.recommended
        ? l10n.updatePolicyTitleRecommended
        : l10n.updatePolicyTitleOptional;
    final message = _action == UpdateAction.recommended
        ? l10n.updatePolicyMessageRecommended
        : l10n.updatePolicyMessageOptional;
    return _overlayStack(
      _UpdateDecisionOverlay(
        mandatory: false,
        titleOverride: title,
        messageOverride: message,
        notice: l10n.updatePolicyGraceNote,
        manifest: manifest,
        installedVersion: _installedVersion,
        installedBuild: _installedBuild,
        onDownload: () => unawaited(_downloadUpdate(manifest)),
        onLater: () => setState(() => _dismissedBuild = manifest.latestBuild),
      ),
      barrier: Colors.black54,
    );
  }
}

class _UpdateDecisionOverlay extends StatelessWidget {
  final bool mandatory;
  final String? titleOverride;
  final String? messageOverride;
  final String? notice;
  final SignedUpdateManifest manifest;
  final String installedVersion;
  final int installedBuild;
  final VoidCallback onDownload;
  final VoidCallback? onLater;

  const _UpdateDecisionOverlay({
    required this.mandatory,
    this.titleOverride,
    this.messageOverride,
    this.notice,
    required this.manifest,
    required this.installedVersion,
    required this.installedBuild,
    required this.onDownload,
    required this.onLater,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final title = titleOverride ?? l10n.updatePolicyTitleMandatory;
    final message = messageOverride ?? l10n.updatePolicyMessageMandatory;
    final accent = mandatory ? scheme.error : scheme.primary;
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Material(
              color: scheme.surface,
              elevation: 12,
              borderRadius: BorderRadius.circular(24),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: mandatory
                        ? scheme.error.withValues(alpha: 0.5)
                        : scheme.outlineVariant,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            mandatory
                                ? Icons.system_update_alt_rounded
                                : Icons.new_releases_rounded,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            title,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      message,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                    ),
                    if (notice != null) ...[
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: Icon(
                              Icons.timer_outlined,
                              size: 16,
                              color: accent,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              notice!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest.withValues(
                          alpha: 0.55,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.updatePolicyVersionLine(
                              installedVersion,
                              installedBuild,
                              manifest.latestVersion,
                              manifest.latestBuild,
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (manifest.reason.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              '${l10n.updatePolicyReasonLabel}: ${manifest.reason}',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                          if (manifest.notes.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              manifest.notes,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                          const SizedBox(height: 6),
                          Text(
                            '${l10n.updatePolicyShaLabel}: ${manifest.sha256.substring(0, 16)}…',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: onDownload,
                      icon: const Icon(Icons.download_rounded),
                      label: Text(l10n.updatePolicyDownload),
                    ),
                    if (onLater != null) ...[
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: onLater,
                        child: Text(l10n.updatePolicyLater),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Text(
                      l10n.updatePolicyInstallHint,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
