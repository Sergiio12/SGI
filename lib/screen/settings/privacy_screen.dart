// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';

import '../../config/design/app_colors.dart';
import '../../providers/settings_provider.dart';
import '../../services/security/pin_credential_hasher.dart';
import '../../utils/logging.dart';
import '../../utils/notification_service_v2.dart';
import '../../widgets/app_text_form_field.dart';
import '../../widgets/settings/settings.dart';

class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key});

  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  Future<void> _showPinSetup(
    BuildContext context,
    SettingsProvider settings,
  ) async {
    final pin = await _showPinDialog(context, isSetup: true);
    if (pin == null) return;
    try {
      final hash = await PinCredentialHasher.hash(pin);
      await settings.setPinLockEnabled(
        value: true,
        pinHash: hash,
        pinLength: pin.length,
      );
      if (context.mounted) {
        showSuccessNotification(AppLocalizations.of(context).pinConfigured);
      }
    } catch (error, stack) {
      AppLogger().error(
        'Could not save app-lock credential',
        category: LogCategory.auth,
        error: error,
        stack: stack,
      );
      if (context.mounted) {
        showErrorDialog(AppLocalizations.of(context).unexpectedError);
      }
    }
  }

  Future<void> _showPinRemove(
    BuildContext context,
    SettingsProvider settings,
  ) async {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.card,
        title: Text(
          l10n.removePin,
          style: TextStyle(color: colors.textPrimary),
        ),
        content: Text(
          l10n.pinRemoveConfirm,
          style: TextStyle(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              l10n.cancel,
              style: TextStyle(color: colors.textSecondary),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: colors.red,
              foregroundColor: BrainColors.readableOn(colors.red),
            ),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await settings.setPinLockEnabled(value: false, pinHash: null);
      } catch (error, stack) {
        AppLogger().error(
          'Could not remove the app-lock credential',
          category: LogCategory.auth,
          error: error,
          stack: stack,
        );
        if (context.mounted) {
          showErrorDialog(l10n.unexpectedError);
        }
      }
    }
  }

  /// Biometric unlock only makes sense with a PIN behind it (the provider
  /// refuses the combination), so the tile stays disabled until the PIN is on.
  /// Turning it on also checks that the device really has an enrolled
  /// biometric: a device with a fingerprint reader and no fingerprint saved
  /// would otherwise show an unlock button that can never succeed.
  Future<void> _setBiometric(
    BuildContext context,
    SettingsProvider settings,
    bool enable,
  ) async {
    final l10n = AppLocalizations.of(context);
    if (!enable) {
      await settings.setBiometricLockEnabled(false);
      return;
    }
    var hasBiometrics = false;
    var authenticated = false;
    try {
      final auth = LocalAuthentication();
      hasBiometrics =
          await auth.canCheckBiometrics &&
          (await auth.getAvailableBiometrics()).isNotEmpty;
      if (hasBiometrics) {
        // Confirm with the native Android prompt before storing the switch:
        // the same BiometricPrompt will be used every time the app unlocks.
        authenticated = await auth.authenticate(
          localizedReason: l10n.lockUnlockReason,
          persistAcrossBackgrounding: true,
          biometricOnly: true,
        );
      }
    } on LocalAuthException catch (error, stack) {
      // Dismissing the native prompt is a normal choice, not a failure.
      if (error.code != LocalAuthExceptionCode.userCanceled) {
        AppLogger().error(
          'Biometric authentication failed',
          category: LogCategory.auth,
          error: error,
          stack: stack,
        );
      }
    } catch (error, stack) {
      AppLogger().error(
        'Biometric availability check failed',
        category: LogCategory.auth,
        error: error,
        stack: stack,
      );
    }
    if (!hasBiometrics) {
      if (context.mounted) {
        showWarningDialog(l10n.biometricNotAvailable);
      }
      return;
    }
    // Cancelling the native prompt is not an error: leave the switch off.
    if (!authenticated) return;
    try {
      await settings.setBiometricLockEnabled(true);
    } on StateError catch (error, stack) {
      AppLogger().error(
        'Biometric lock refused',
        category: LogCategory.auth,
        error: error,
        stack: stack,
      );
      if (context.mounted) {
        showErrorDialog(l10n.unexpectedError);
      }
    }
  }

  Future<String?> _showPinDialog(
    BuildContext context, {
    required bool isSetup,
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => _PinDialog(isSetup: isSetup),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = context.watch<SettingsProvider>();
    final lockTimeoutOptions = _lockTimeoutOptions(l10n);
    final lockTimeoutValue = settings.lockTimeoutMinutes;
    if (!lockTimeoutOptions.any((o) => o.$1 == lockTimeoutValue)) {
      lockTimeoutOptions.add((
        lockTimeoutValue,
        l10n.minutesCount(lockTimeoutValue),
      ));
    }

    return SettingsPage(
      title: l10n.settingsPrivacy,
      children: [
        SettingsSectionHeader(title: l10n.appLockSection),
        SettingsGroup(
          children: [
            SettingsSwitchTile(
              icon: Icons.pin_outlined,
              title: l10n.pinLockTitle,
              subtitle: settings.pinLockEnabled
                  ? l10n.pinConfigured
                  : l10n.pinLockSubtitle,
              value: settings.pinLockEnabled,
              onChanged: (v) {
                if (v) {
                  unawaited(_showPinSetup(context, settings));
                } else {
                  unawaited(_showPinRemove(context, settings));
                }
              },
            ),
            SettingsSwitchTile(
              icon: Icons.fingerprint_rounded,
              title: l10n.biometricLockTitle,
              subtitle: settings.pinLockEnabled
                  ? l10n.biometricLockSubtitle
                  : l10n.biometricRequiresPin,
              value: settings.biometricLockEnabled,
              enabled: settings.pinLockEnabled,
              onChanged: (v) => unawaited(_setBiometric(context, settings, v)),
            ),
          ],
        ),
        if (settings.pinLockEnabled) ...[
          SettingsSectionHeader(title: l10n.lockTimeoutSection),
          SettingsGroup(
            children: [
              SettingsDropdownTile(
                icon: Icons.timer_outlined,
                title: l10n.settingsLockAfter,
                subtitle: l10n.settingsLockTimeout,
                value: lockTimeoutValue.toString(),
                options: [
                  for (final option in lockTimeoutOptions)
                    (option.$1.toString(), option.$2),
                ],
                onChanged: (value) {
                  final minutes = int.tryParse(value);
                  if (minutes != null) settings.setLockTimeoutMinutes(minutes);
                },
              ),
            ],
          ),
        ],
        SettingsSectionHeader(title: l10n.advancedPrivacySection),
        SettingsGroup(
          children: [
            SettingsSwitchTile(
              icon: Icons.switch_account_rounded,
              title: l10n.hideInMultitasking,
              subtitle: l10n.hideInMultitaskingSubtitle,
              value: settings.secureScreen,
              onChanged: (v) => settings.setSecureScreen(v),
            ),
          ],
        ),
      ],
    );
  }
}

class _PinDialog extends StatefulWidget {
  final bool isSetup;

  const _PinDialog({required this.isSetup});

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _pinController = TextEditingController();
  final _confirmController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _pinController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.of(context).pop(_pinController.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final inputStyle = TextStyle(
      color: colors.textPrimary,
      fontSize: 24,
      letterSpacing: 8,
    );

    return AlertDialog(
      scrollable: true,
      backgroundColor: colors.card,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: Text(
        widget.isSetup ? l10n.createPin : l10n.enterPin,
        style: TextStyle(
          color: colors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextFormField(
              controller: _pinController,
              autofocus: true,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              maxLength: 6,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              keyboardType: TextInputType.number,
              textInputAction: widget.isSetup
                  ? TextInputAction.next
                  : TextInputAction.done,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: inputStyle,
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                counterText: '',
                hintText: l10n.pinHint,
                hintStyle: TextStyle(color: colors.textTertiary),
              ),
              validator: (v) {
                if (v == null || v.length < 4) return l10n.pinMinLength;
                if (v.length > 6) return l10n.pinMaxLength;
                return null;
              },
              onFieldSubmitted: widget.isSetup
                  ? (_) => FocusScope.of(context).nextFocus()
                  : (_) => _submit(),
            ),
            if (widget.isSetup) ...[
              const SizedBox(height: 12),
              AppTextFormField(
                controller: _confirmController,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                maxLength: 6,
                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: inputStyle,
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  counterText: '',
                  hintText: l10n.confirmPin,
                  hintStyle: TextStyle(color: colors.textTertiary),
                ),
                validator: (v) {
                  if (v != _pinController.text) return l10n.pinMismatch;
                  return null;
                },
                onFieldSubmitted: (_) => _submit(),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            l10n.cancel,
            style: TextStyle(color: colors.textSecondary),
          ),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.confirm)),
      ],
    );
  }
}

List<(int, String)> _lockTimeoutOptions(AppLocalizations l10n) => [
  (0, l10n.settingsImmediately),
  (1, l10n.oneMinute),
  (5, l10n.minutesCount(5)),
  (15, l10n.minutesCount(15)),
  (30, l10n.minutesCount(30)),
  (60, l10n.oneHour),
];
