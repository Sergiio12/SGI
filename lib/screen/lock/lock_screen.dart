// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/settings_provider.dart';
import '../../services/security/pin_credential_hasher.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/logging.dart';

/// Full-screen app lock.
///
/// The layout is intentionally quiet: the app mark, a title, the PIN dots, one
/// secondary action and a large keypad. The dots blink grey while the PIN is
/// verified, then turn red for 1.5 s (with the error) or green for 1 s before
/// the app unlocks.
class LockScreen extends StatefulWidget {
  final VoidCallback onUnlocked;

  const LockScreen({super.key, required this.onUnlocked});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

enum _DotFeedback { idle, checking, error, success }

class _LockScreenState extends State<LockScreen>
    with SingleTickerProviderStateMixin {
  String _pin = '';
  int _pinLength = 4;
  String? _errorText;
  bool _processing = false;
  bool _biometricAvailable = false;
  bool _biometricLockEnabled = false;
  int _remainingLockoutSeconds = 0;
  Timer? _lockoutTimer;
  int _feedbackGeneration = 0;
  _DotFeedback _feedback = _DotFeedback.idle;

  late final AnimationController _pulseController;
  late final Animation<double> _pulse;
  late final SettingsProvider _settings;

  final LocalAuthentication _localAuth = LocalAuthentication();

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider>();
    _settings = settings;
    _pinLength = settings.pinLength.clamp(4, 6);
    _biometricLockEnabled = settings.biometricLockEnabled;
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      lowerBound: 0.35,
      upperBound: 1,
      value: 1,
    );
    _pulse = CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut);
    final remaining = settings.pinLockoutRemaining;
    if (remaining > Duration.zero) {
      _remainingLockoutSeconds = remaining.inSeconds + 1;
      _startLockoutCountdown();
    }
    unawaited(_prepareDeviceAuth());
  }

  bool get _pinBlocked => _remainingLockoutSeconds > 0;

  void _startLockoutCountdown() {
    _lockoutTimer?.cancel();
    if (_remainingLockoutSeconds <= 0) return;
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      var served = false;
      setState(() {
        _remainingLockoutSeconds = (_remainingLockoutSeconds - 1).clamp(
          0,
          86400,
        );
        if (_remainingLockoutSeconds == 0) {
          _errorText = null;
          _feedback = _DotFeedback.idle;
          _pulseController.stop();
          _pulseController.value = 1;
          served = true;
        }
      });
      if (served) unawaited(_settings.markPinLockoutServed());
      if (_remainingLockoutSeconds <= 0) timer.cancel();
    });
  }

  Future<void> _prepareDeviceAuth() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final enrolled = await _localAuth.getAvailableBiometrics();
      if (!mounted) return;
      setState(() {
        _biometricAvailable = canCheck && enrolled.isNotEmpty;
      });
      final settings = context.read<SettingsProvider>();
      if (!_biometricAvailable || !settings.biometricLockEnabled) return;

      // Let the screen settle before opening the system prompt. If the user
      // already started typing, respect that and leave the keypad in front.
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (mounted && _pin.isEmpty && !_processing) {
        await _authenticateWithDevice(biometricOnly: true);
      }
    } catch (error) {
      logDebug('Device authentication availability check failed', error);
    }
  }

  Future<void> _authenticateWithDevice({required bool biometricOnly}) async {
    if (_processing) return;
    setState(() => _processing = true);
    final l10n = AppLocalizations.of(context);
    try {
      final authenticated = await _localAuth.authenticate(
        localizedReason: l10n.lockUnlockReason,
        persistAcrossBackgrounding: true,
        biometricOnly: biometricOnly,
      );
      if (!mounted) return;
      if (authenticated) {
        widget.onUnlocked();
      } else {
        setState(() => _processing = false);
      }
    } catch (error) {
      logDebug('Device authentication failed', error);
      if (!mounted) return;
      setState(() => _processing = false);
    }
  }

  void _onDigit(String digit) {
    if (_processing || _pinBlocked) return;
    if (_pin.length >= _pinLength) return;
    HapticHelper.selection();
    setState(() {
      if (_errorText != null) _errorText = null;
      _pin += digit;
    });
    if (_pin.length == _pinLength) {
      unawaited(_validatePin());
    }
  }

  void _onDelete() {
    if (_processing || _pinBlocked || _pin.isEmpty) return;
    HapticHelper.light();
    setState(() {
      _errorText = null;
      _pin = _pin.substring(0, _pin.length - 1);
    });
  }

  Future<void> _validatePin() async {
    if (_processing || _pinBlocked) return;
    setState(() {
      _processing = true;
      _errorText = null;
      _feedback = _DotFeedback.checking;
    });
    _pulseController.repeat(reverse: true);
    final settings = context.read<SettingsProvider>();
    final l10n = AppLocalizations.of(context);
    final enteredPin = _pin;
    final generation = ++_feedbackGeneration;
    // Run the minimum blink in parallel with verification so a fast hash does
    // not make the grey phase longer than it needs to be.
    final minimumChecking = Future<void>.delayed(
      const Duration(milliseconds: 480),
    );
    final storedHash = settings.privacy.pinHash;
    var isValid = false;
    var verificationFailed = false;
    try {
      isValid = await PinCredentialHasher.verify(enteredPin, storedHash);
    } catch (error, stack) {
      // A corrupt hash or secure-store failure is not a wrong PIN: do not
      // count it as a failed attempt, or the user locks themselves out.
      verificationFailed = true;
      AppLogger().error(
        'PIN verification failed unexpectedly',
        category: LogCategory.auth,
        error: error,
        stack: stack,
      );
    }

    if (isValid && PinCredentialHasher.isLegacy(storedHash)) {
      try {
        final upgradedHash = await PinCredentialHasher.hash(enteredPin);
        await settings.setPinLockEnabled(
          value: true,
          pinHash: upgradedHash,
          pinLength: _pinLength,
        );
      } catch (error, stack) {
        // The PIN was correct; a failed upgrade must not block the unlock.
        AppLogger().warning(
          'Could not upgrade the stored PIN hash',
          category: LogCategory.auth,
          error: error,
          stack: stack,
        );
      }
    }

    if (isValid) {
      _lockoutTimer?.cancel();
      // A clear failure must not keep a correct PIN locked out.
      try {
        await settings.clearPinFailures();
      } catch (error, stack) {
        AppLogger().warning(
          'Could not clear the failed PIN attempts',
          category: LogCategory.auth,
          error: error,
          stack: stack,
        );
      }
    }

    await minimumChecking;
    if (!mounted || generation != _feedbackGeneration) return;
    _pulseController.stop();
    _pulseController.value = 1;

    if (verificationFailed) {
      setState(() {
        _pin = '';
        _feedback = _DotFeedback.idle;
        _processing = false;
        _errorText = l10n.errorOccurred;
      });
      HapticHelper.heavy();
      return;
    }

    if (isValid) {
      setState(() {
        _feedback = _DotFeedback.success;
        _errorText = null;
      });
      HapticHelper.medium();
      await Future<void>.delayed(const Duration(seconds: 1));
      if (!mounted || generation != _feedbackGeneration) return;
      widget.onUnlocked();
      return;
    }

    // Show the red feedback immediately; the failed attempt is persisted
    // while the 1.5 s timer runs instead of delaying the result.
    setState(() {
      _feedback = _DotFeedback.error;
      _errorText = l10n.pinIncorrectRetry;
    });
    HapticHelper.heavy();
    final registerFailure = _registerFailedAttempt(settings);
    await Future.wait([
      Future<void>.delayed(const Duration(milliseconds: 1500)),
      registerFailure,
    ]);
    if (!mounted || generation != _feedbackGeneration) return;
    setState(() {
      _pin = '';
      _feedback = _DotFeedback.idle;
      _processing = false;
    });
    final remaining = settings.pinLockoutRemaining;
    if (remaining > Duration.zero) {
      _remainingLockoutSeconds = remaining.inSeconds + 1;
      _startLockoutCountdown();
    }
  }

  Future<void> _registerFailedAttempt(SettingsProvider settings) async {
    try {
      await settings.registerFailedPinAttempt();
    } catch (error, stack) {
      AppLogger().warning(
        'Could not persist the failed PIN attempt',
        category: LogCategory.auth,
        error: error,
        stack: stack,
      );
    }
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final isLight = Theme.of(context).brightness == Brightness.light;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: colors.scaffoldBackground,
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            Positioned(
              top: -180,
              left: -120,
              right: -120,
              height: 620,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      colors: [
                        colors.accent.withValues(alpha: isLight ? 0.18 : 0.28),
                        colors.accent.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxHeight < 700;
                  final padding = EdgeInsets.fromLTRB(
                    compact ? 22 : 28,
                    compact ? 8 : 18,
                    compact ? 22 : 28,
                    compact ? 12 : 20,
                  );
                  return SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    padding: padding,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (constraints.maxHeight - padding.vertical)
                            .clamp(0.0, double.infinity),
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 340),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildTopBar(colors, l10n, compact),
                              SizedBox(height: compact ? 4 : 12),
                              _buildBrand(colors, l10n, compact),
                              SizedBox(height: compact ? 20 : 30),
                              _buildPinDots(colors, compact),
                              SizedBox(height: compact ? 4 : 8),
                              _buildErrorText(colors, l10n, compact),
                              SizedBox(height: compact ? 8 : 16),
                              _buildNumpad(colors, l10n, compact),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BrainColors colors, AppLocalizations l10n, bool compact) {
    return Row(
      children: [
        _RoundBackButton(
          icon: Icons.arrow_back_ios_new_rounded,
          label: l10n.close,
          size: compact ? 38 : 42,
          background: colors.surface.withValues(alpha: 0.6),
          foreground: colors.textSecondary,
          onTap: () => unawaited(SystemNavigator.pop()),
        ),
        const Spacer(),
        Icon(
          Icons.lock_outline_rounded,
          size: 18,
          color: colors.textTertiary.withValues(alpha: 0.7),
        ),
      ],
    );
  }

  Widget _buildBrand(BrainColors colors, AppLocalizations l10n, bool compact) {
    final size = compact ? 56.0 : 64.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          padding: EdgeInsets.all(compact ? 12 : 14),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.accent.withValues(alpha: 0.16),
            border: Border.all(color: colors.accent.withValues(alpha: 0.4)),
            boxShadow: [
              BoxShadow(
                color: colors.accent.withValues(alpha: 0.22),
                blurRadius: 26,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Image.asset(
            'assets/app_icon.png',
            color: colors.textPrimary,
            colorBlendMode: BlendMode.srcIn,
            fit: BoxFit.contain,
          ),
        ),
        SizedBox(height: compact ? 10 : 12),
        Text(
          l10n.appTitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: compact ? 24 : 28,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          l10n.lockEnterPin,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: compact ? 12.5 : 13.5,
            fontWeight: FontWeight.w500,
            color: colors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildPinDots(BrainColors colors, bool compact) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final emptyColor = isDark
        ? colors.textSecondary.withValues(alpha: 0.34)
        : colors.textTertiary.withValues(alpha: 0.30);
    final size = compact ? 12.0 : 14.0;

    return Semantics(
      label: AppLocalizations.of(context).lockEnterPin,
      value: '${_pin.length} / $_pinLength',
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, _) {
          final pulse = _feedback == _DotFeedback.checking ? _pulse.value : 1.0;
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _pinLength; i++)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: compact ? 11 : 14),
                  child: Opacity(
                    opacity: pulse,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOut,
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _dotColor(i, colors, emptyColor),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Color _dotColor(int index, BrainColors colors, Color emptyColor) {
    if (_feedback == _DotFeedback.checking) {
      return colors.textSecondary.withValues(alpha: 0.55);
    }
    if (_feedback == _DotFeedback.error) return colors.red;
    if (_feedback == _DotFeedback.success) return colors.green;
    return index < _pin.length ? colors.textPrimary : emptyColor;
  }

  Widget _buildErrorText(
    BrainColors colors,
    AppLocalizations l10n,
    bool compact,
  ) {
    final message = _pinBlocked
        ? l10n.pinTryAgainInSeconds(_remainingLockoutSeconds)
        : (_feedback == _DotFeedback.checking ||
                  _feedback == _DotFeedback.success
              ? null
              : _errorText);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: compact ? 38 : 44),
      child: Center(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: message == null
              ? const SizedBox.shrink(key: ValueKey('no_error'))
              : Text(
                  message,
                  key: const ValueKey('error'),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: BrainColors.validationError,
                    fontSize: compact ? 13 : 14,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildNumpad(BrainColors colors, AppLocalizations l10n, bool compact) {
    final size = compact ? 58.0 : 68.0;
    final gap = compact ? 10.0 : 14.0;
    final enabled = !_processing && !_pinBlocked;
    final biometric = _biometricAvailable && _biometricLockEnabled;

    Widget digit(String value) => _NumpadKey(
      digit: value,
      semanticLabel: value,
      size: size,
      enabled: enabled,
      onTap: () => _onDigit(value),
    );

    Widget row(List<Widget> keys) => Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < keys.length; i++) ...[
          if (i > 0) SizedBox(width: gap),
          keys[i],
        ],
      ],
    );

    Widget emptySlot() => SizedBox(width: size, height: size);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row([digit('1'), digit('2'), digit('3')]),
        SizedBox(height: gap),
        row([digit('4'), digit('5'), digit('6')]),
        SizedBox(height: gap),
        row([digit('7'), digit('8'), digit('9')]),
        SizedBox(height: gap),
        row([
          if (biometric)
            _NumpadKey(
              icon: Icons.fingerprint_rounded,
              semanticLabel: l10n.biometricLockTitle,
              size: size,
              enabled: !_processing,
              accent: true,
              onTap: () => _authenticateWithDevice(biometricOnly: true),
            )
          else
            emptySlot(),
          digit('0'),
          _NumpadKey(
            icon: Icons.backspace_outlined,
            semanticLabel: l10n.delete,
            size: size,
            enabled: _pin.isNotEmpty && enabled,
            onTap: _onDelete,
          ),
        ]),
      ],
    );
  }
}

class _RoundBackButton extends StatelessWidget {
  const _RoundBackButton({
    required this.icon,
    required this.label,
    required this.size,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final double size;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: background,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: size * 0.42, color: foreground),
          ),
        ),
      ),
    );
  }
}

class _NumpadKey extends StatelessWidget {
  const _NumpadKey({
    required this.semanticLabel,
    this.digit,
    this.icon,
    required this.size,
    required this.enabled,
    required this.onTap,
    this.accent = false,
  }) : assert((digit == null) != (icon == null));

  final String semanticLabel;
  final String? digit;
  final IconData? icon;
  final double size;
  final bool enabled;
  final VoidCallback onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final foreground = enabled
        ? (accent ? colors.accentText : colors.textPrimary)
        : colors.textTertiary.withValues(alpha: 0.45);
    return Semantics(
      button: true,
      label: semanticLabel,
      child: SizedBox(
        width: size,
        height: size,
        child: Material(
          color: enabled
              ? colors.surface
              : colors.surface.withValues(alpha: 0.45),
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? onTap : null,
            customBorder: const CircleBorder(),
            splashColor: colors.accent.withValues(alpha: 0.18),
            highlightColor: colors.accent.withValues(alpha: 0.1),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: colors.border.withValues(alpha: enabled ? 0.7 : 0.3),
                ),
              ),
              child: Center(
                child: digit != null
                    ? Text(
                        digit!,
                        style: TextStyle(
                          fontSize: size * 0.4,
                          fontWeight: FontWeight.w500,
                          color: foreground,
                        ),
                      )
                    : Icon(icon, size: size * 0.34, color: foreground),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
