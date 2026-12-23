// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/typography.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/settings/settings.dart';

class AccessibilitySettingsScreen extends StatelessWidget {
  const AccessibilitySettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = context.watch<SettingsProvider>();

    return SettingsPage(
      title: l10n.settingsAccessibilityInteractions,
      children: [
        SettingsSectionHeader(title: l10n.settingsSectionFontScale),
        SettingsSliderTile(
          icon: Icons.text_fields_rounded,
          title: l10n.settingsFontSize,
          subtitle: _scaleLabel(l10n, settings.fontScale),
          valueLabel: '${settings.fontScale.toStringAsFixed(1)}x',
          value: settings.fontScale,
          min: BrainFontScale.min,
          max: BrainFontScale.max,
          divisions: 7,
          minLabel: '0.8x',
          maxLabel: '1.15x',
          onChanged: settings.setFontScale,
        ),
        SettingsSectionHeader(title: l10n.settingsSectionLayout),
        SettingsGroup(
          children: [
            SettingsSwitchTile(
              icon: Icons.density_medium_rounded,
              title: l10n.settingsCompactMode,
              subtitle: l10n.settingsCompactModeSubtitle,
              value: settings.compactMode,
              onChanged: settings.setCompactMode,
            ),
            SettingsSwitchTile(
              icon: Icons.motion_photos_off_rounded,
              title: l10n.settingsReduceMotion,
              subtitle: l10n.settingsReduceMotionSubtitle,
              value: settings.reduceMotion,
              onChanged: settings.setReduceMotion,
            ),
          ],
        ),
        SettingsSectionHeader(title: l10n.settingsHapticFeedback),
        SettingsGroup(
          children: [
            SettingsSwitchTile(
              icon: Icons.vibration_rounded,
              title: l10n.settingsHapticFeedback,
              subtitle: l10n.settingsHapticFeedbackSubtitle,
              value: settings.hapticFeedback,
              onChanged: settings.setHapticFeedback,
            ),
            if (settings.hapticFeedback)
              SettingsDropdownTile(
                icon: Icons.graphic_eq_rounded,
                title: l10n.settingsHapticIntensity,
                subtitle: l10n.settingsHapticIntensitySubtitle,
                value: settings.hapticIntensity,
                options: [
                  ('low', l10n.priorityLow),
                  ('medium', l10n.priorityMedium),
                  ('high', l10n.priorityHigh),
                ],
                onChanged: settings.setHapticIntensity,
              ),
          ],
        ),
      ],
    );
  }
}

String _scaleLabel(AppLocalizations l10n, double scale) {
  if (scale < 0.9) return l10n.settingsFontScaleSmall;
  if (scale < 1.0) return l10n.settingsFontScaleNormal;
  if (scale < 1.1) return l10n.settingsFontScaleLarge;
  return l10n.settingsFontScaleExtraLarge;
}
