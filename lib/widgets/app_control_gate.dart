// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/settings_provider.dart';
import '../services/app_control_service.dart';

/// Applies the signed remote maintenance flag.
///
/// The owner can publish channel/app-config.json with private signing tooling
/// kept outside this repository.
/// While maintenance is active the whole app is blocked with a non-dismissible
/// screen; module switches are applied by the home navigation. Network or
/// validation errors keep the last verified cache (fail-open) so a temporary
/// GitHub outage can never brick the app.
class AppControlGate extends StatefulWidget {
  final Widget child;

  /// Test hook: skip the network refresh and rely on the current notifier.
  final Future<void> Function()? refreshOverride;

  const AppControlGate({super.key, required this.child, this.refreshOverride});

  @override
  State<AppControlGate> createState() => _AppControlGateState();
}

class _AppControlGateState extends State<AppControlGate>
    with WidgetsBindingObserver {
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_refresh(force: true));
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refresh());
    }
  }

  Future<void> _refresh({bool force = false}) async {
    if (_refreshing || !mounted) return;
    _refreshing = true;
    try {
      if (widget.refreshOverride != null) {
        await widget.refreshOverride!();
        return;
      }
      // Widget tests run with buildNumber 0; do not leave network timers behind
      // there (the same guard exists in UpdatePolicyGate).
      try {
        final info = await PackageInfo.fromPlatform();
        if ((int.tryParse(info.buildNumber) ?? 0) <= 0) return;
      } catch (_) {
        return;
      }
      if (!mounted) return;
      final settings = context.read<SettingsProvider>();
      await AppControlService.refresh(settings, force: force);
    } catch (_) {
      // The service already logs and fails open; never break the app tree.
    } finally {
      _refreshing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<RemoteAppControl>(
      valueListenable: AppControlService.current,
      builder: (context, control, child) {
        if (!control.maintenance) return child!;
        final l10n = AppLocalizations.of(context);
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final message = control.maintenanceMessage.trim().isEmpty
            ? l10n.appMaintenanceMessage
            : control.maintenanceMessage.trim();
        return Stack(
          children: [
            child!,
            const Positioned.fill(
              child: ModalBarrier(dismissible: false, color: Colors.black87),
            ),
            Positioned.fill(
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Material(
                        color: scheme.surface,
                        elevation: 12,
                        borderRadius: BorderRadius.circular(24),
                        child: Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: scheme.error.withValues(alpha: 0.45),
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
                                      color: scheme.error.withValues(
                                        alpha: 0.14,
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Icon(
                                      Icons.build_circle_outlined,
                                      color: scheme.error,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      l10n.appMaintenanceTitle,
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Text(
                                message,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                onPressed: () =>
                                    unawaited(_refresh(force: true)),
                                icon: const Icon(Icons.refresh_rounded),
                                label: Text(l10n.appMaintenanceRetry),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
      child: widget.child,
    );
  }
}
