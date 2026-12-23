// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../config/design/typography.dart';
import '../../config/theme.dart';
import '../../providers/settings_provider.dart';
import '../../utils/notification_service_v2.dart';
import '../../widgets/color_spectrum_picker.dart';
import '../../widgets/settings/settings.dart';

class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SettingsProvider>(
      builder: (context, settings, _) {
        final l10n = AppLocalizations.of(context);
        final colors = BrainColors.of(context);
        return SettingsPage(
          title: l10n.appearance,
          children: [
            SettingsSectionHeader(title: l10n.settingsSectionTheme),
            SettingsGroup(
              children: [
                _ThemeOption(
                  icon: Icons.brightness_5_outlined,
                  title: l10n.themeLight,
                  subtitle: l10n.appearanceThemeLightSubtitle,
                  selected: settings.themeMode == ThemeMode.light,
                  onTap: () => settings.setThemeMode(ThemeMode.light),
                ),
                _ThemeOption(
                  icon: Icons.nightlight_round,
                  title: l10n.themeDark,
                  subtitle: l10n.appearanceThemeDarkSubtitle,
                  selected: settings.themeMode == ThemeMode.dark,
                  onTap: () => settings.setThemeMode(ThemeMode.dark),
                ),
                _ThemeOption(
                  icon: Icons.settings_brightness_outlined,
                  title: l10n.themeSystem,
                  subtitle: l10n.appearanceThemeSystemSubtitle,
                  selected: settings.themeMode == ThemeMode.system,
                  onTap: () => settings.setThemeMode(ThemeMode.system),
                ),
              ],
            ),
            SettingsSectionHeader(title: l10n.settingsSectionAccent),
            _AccentColorPicker(
              selectedColor: settings.accentColor,
              useDynamicColor: settings.useDynamicColor,
              onColorSelected: (color) => settings.setAccentColor(color),
              onDynamicToggle: (v) => settings.setUseDynamicColor(v),
            ),
            SettingsSectionHeader(title: l10n.settingsSectionEffects),
            SettingsGroup(
              children: [
                SettingsSliderTile(
                  icon: Icons.rounded_corner_rounded,
                  title: l10n.appearanceCornerRadius,
                  subtitle: l10n.appearanceCornerRadiusSubtitle,
                  valueLabel: '${settings.cornerRadius.toStringAsFixed(1)}x',
                  value: settings.cornerRadius,
                  min: 0,
                  max: 2,
                  divisions: 8,
                  onChanged: settings.setCornerRadius,
                ),
                SettingsSliderTile(
                  icon: Icons.speed_rounded,
                  title: l10n.appearanceAnimationSpeed,
                  subtitle: l10n.appearanceAnimationSpeedSubtitle,
                  valueLabel: '${settings.animationSpeed.toStringAsFixed(2)}x',
                  value: settings.animationSpeed,
                  min: BrainTheme.animationSpeedMin,
                  max: BrainTheme.animationSpeedMax,
                  divisions: 15,
                  onChanged: settings.setAnimationSpeed,
                ),
                SettingsSwitchTile(
                  icon: Icons.nightlight_round,
                  title: l10n.appearanceOledBlack,
                  subtitle: l10n.appearanceOledBlackSubtitle,
                  value: settings.oledBlack,
                  onChanged: settings.setOledBlack,
                ),
                SettingsSwitchTile(
                  icon: Icons.opacity_rounded,
                  title: l10n.appearanceReduceTransparency,
                  subtitle: l10n.appearanceReduceTransparencySubtitle,
                  value: settings.reduceTransparency,
                  onChanged: settings.setReduceTransparency,
                ),
              ],
            ),
            SettingsSectionHeader(title: l10n.settingsSectionTypography),
            SettingsDropdownTile(
              icon: Icons.font_download_outlined,
              title: l10n.appearanceFontFamily,
              subtitle: l10n.appearanceFontFamilySubtitle,
              value: settings.fontFamily,
              options: BrainTypography.availableFamilies
                  .map((family) => (family, family))
                  .toList(),
              onChanged: settings.setFontFamily,
            ),
            SettingsSectionHeader(title: l10n.settingsSectionPreview),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              height: 116,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: settings.themeMode == ThemeMode.light
                    ? Colors.white
                    : colors.card,
                borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
                border: Border.all(color: colors.hairline),
              ),
              child: Row(
                children: [
                  Container(width: 3, color: settings.accentColor),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          l10n.appTitle,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.appearanceAccentNote,
                          style: TextStyle(
                            fontSize: 13,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SettingsTile(
              icon: Icons.restore_rounded,
              title: l10n.settingsAppearanceReset,
              subtitle: l10n.settingsAppearanceResetSubtitle,
              onTap: () => _confirmReset(context, settings),
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }

  Future<void> _confirmReset(
    BuildContext context,
    SettingsProvider settings,
  ) async {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.card,
        title: Text(
          l10n.settingsAppearanceReset,
          style: TextStyle(color: colors.textPrimary),
        ),
        content: Text(
          l10n.settingsAppearanceResetConfirm,
          style: TextStyle(color: colors.textSecondary, height: 1.4),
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
            child: Text(l10n.settingsAppearanceReset),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await settings.resetAppearanceToDefaults();
    if (context.mounted) {
      showSuccessNotification(l10n.settingsAppearanceResetDone);
    }
  }
}

class _AccentColorPicker extends StatelessWidget {
  final Color selectedColor;
  final bool useDynamicColor;
  final ValueChanged<Color> onColorSelected;
  final ValueChanged<bool> onDynamicToggle;

  const _AccentColorPicker({
    required this.selectedColor,
    required this.useDynamicColor,
    required this.onColorSelected,
    required this.onDynamicToggle,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          children: [
            SettingsSwitchTile(
              icon: Icons.auto_awesome_rounded,
              title: l10n.appearanceDynamicColor,
              subtitle: l10n.appearanceDynamicColorSubtitle,
              value: useDynamicColor,
              onChanged: onDynamicToggle,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ColorChoicePicker(
            values: BrainColors.offeredAccents
                .map((color) => color.toARGB32())
                .toList(),
            selectedValue: useDynamicColor ? -1 : selectedColor.toARGB32(),
            hasSelection: !useDynamicColor,
            size: 48,
            title: l10n.goalChooseColor,
            onChanged: (value) {
              onDynamicToggle(false);
              onColorSelected(Color(value));
            },
          ),
        ),
      ],
    );
  }
}

class _ThemeOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            child: Icon(
              icon,
              size: 20,
              color: selected ? colors.accentText : colors.textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (selected) ...[
            const SizedBox(width: 8),
            Icon(Icons.check_rounded, size: 20, color: colors.accentText),
          ],
        ],
      ),
    );
    if (SettingsGroup.isGrouped(context)) {
      return InkWell(onTap: onTap, child: content);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
      child: Material(
        color: colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
          side: BorderSide(color: colors.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: content),
      ),
    );
  }
}
