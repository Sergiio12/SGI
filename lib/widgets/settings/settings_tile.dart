// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../utils/haptic_helper.dart';

/// Soft panel for rich settings content (editors, previews). Simple rows do
/// not use this: they stay open on the page without a box around each item.
class SettingsCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry margin;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const SettingsCard({
    super.key,
    required this.child,
    this.margin = const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final radius = BorderRadius.circular(BrainRadius.scale(16));
    return Padding(
      padding: margin,
      child: Material(
        color: colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: colors.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              ),
      ),
    );
  }
}

/// Group of related settings rows rendered as a soft rounded card.
class SettingsGroup extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsetsGeometry margin;

  const SettingsGroup({
    super.key,
    required this.children,
    this.margin = const EdgeInsets.fromLTRB(16, 2, 16, 4),
  });

  /// Whether the calling widget is being rendered inside a group and should
  /// use the group row padding instead of drawing its own outer spacing.
  static bool isGrouped(BuildContext context) =>
      _SettingsGroupScope.of(context);

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: margin,
      child: Material(
        color: colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
          side: BorderSide(color: colors.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          container: true,
          child: _SettingsGroupScope(
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Divider(
                        height: 1,
                        thickness: 1,
                        color: colors.hairline,
                      ),
                    ),
                  children[i],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsGroupScope extends InheritedWidget {
  const _SettingsGroupScope({required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SettingsGroupScope>() != null;

  @override
  bool updateShouldNotify(_SettingsGroupScope oldWidget) => false;
}

/// Label + field input decoration used inside rich settings panels.
InputDecoration settingsFieldDecoration(
  BuildContext context, {
  String? hintText,
}) {
  final colors = BrainColors.of(context);
  return InputDecoration(
    hintText: hintText,
    hintStyle: TextStyle(color: colors.textTertiary, fontSize: 13),
    filled: true,
    fillColor: colors.surface,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(BrainRadius.scale(12)),
      borderSide: BorderSide(color: colors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(BrainRadius.scale(12)),
      borderSide: BorderSide(color: colors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(BrainRadius.scale(12)),
      borderSide: BorderSide(color: colors.accent, width: 1.5),
    ),
  );
}

/// Shared row frame: 16px horizontal inset keeps every row aligned with the
/// section captions and the group dividers.
class _SettingsRowFrame extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const _SettingsRowFrame({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return Material(
      type: MaterialType.transparency,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

class SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Outer spacing used only when the tile is rendered standalone. Inside a
  /// [SettingsGroup] rows are flush with the group.
  final EdgeInsetsGeometry margin;

  const SettingsTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle = '',
    this.trailing,
    this.onTap,
    this.margin = const EdgeInsets.symmetric(vertical: 1),
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final header = _SettingsHeader(
      icon: icon,
      title: title,
      subtitle: subtitle,
      trailing:
          trailing ??
          (onTap != null
              ? Icon(
                  Icons.chevron_right_rounded,
                  color: colors.textTertiary,
                  size: 20,
                )
              : null),
    );
    if (_SettingsGroupScope.of(context)) {
      return _SettingsRowFrame(onTap: onTap, child: header);
    }
    return Padding(
      padding: margin,
      child: _SettingsRowFrame(onTap: onTap, child: header),
    );
  }
}

class SettingsSwitchTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  /// A setting that depends on another one stays visible but cannot be
  /// toggled: hiding it would leave the user wondering where it went, and
  /// letting it work would break the dependency.
  final bool enabled;

  const SettingsSwitchTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final accent = colors.accent;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: SettingsTile(
        icon: icon,
        title: title,
        subtitle: subtitle,
        trailing: Switch(
          value: value,
          activeTrackColor: accent.withValues(alpha: 0.5),
          activeThumbColor: accent,
          onChanged: enabled
              ? (v) {
                  HapticHelper.light();
                  onChanged(v);
                }
              : null,
        ),
        onTap: enabled
            ? () {
                HapticHelper.light();
                onChanged(!value);
              }
            : null,
      ),
    );
  }
}

class SettingsNavigationTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const SettingsNavigationTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SettingsTile(
      icon: icon,
      title: title,
      subtitle: subtitle,
      onTap: onTap,
    );
  }
}

class SettingsDropdownTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String value;
  final List<(String, String)> options; // (value, label)
  final ValueChanged<String> onChanged;

  const SettingsDropdownTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    // The stored value can come from an imported backup and fall outside the
    // option list (a country code this version does not know, ...). The
    // dropdown throws when its value has no item, so show the raw value
    // instead of crashing; picking any option replaces it.
    // A value that was never set is '' and would render as a blank row, so it
    // gets the same dash the rest of the app uses for "no value".
    final effectiveOptions = options.any((o) => o.$1 == value)
        ? options
        : [...options, (value, value.isEmpty ? '—' : value)];
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SettingsHeader(icon: icon, title: title, subtitle: subtitle),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.only(left: 2, right: 2),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.hairline)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              dropdownColor: colors.card,
              icon: Icon(
                Icons.expand_more_rounded,
                size: 20,
                color: colors.textTertiary,
              ),
              // Keep the app's font family when the user changes it; a bare
              // TextStyle ignored the theme and fell back to the platform
              // default.
              style:
                  (Theme.of(context).textTheme.bodyMedium ?? const TextStyle())
                      .copyWith(
                        color: colors.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                      ),
              items: effectiveOptions
                  .map(
                    (o) => DropdownMenuItem(
                      value: o.$1,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(o.$2, overflow: TextOverflow.ellipsis),
                          ),
                          if (o.$1 == value)
                            Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: colors.accentText,
                            ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) {
                  HapticHelper.light();
                  onChanged(v);
                }
              },
            ),
          ),
        ),
      ],
    );
    final row = _SettingsRowFrame(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: content,
    );
    if (_SettingsGroupScope.of(context)) return row;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: row,
    );
  }
}

class SettingsRadioGroupTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<(String, String, IconData?)> options; // (value, label, icon)
  final String selectedValue;
  final ValueChanged<String> onChanged;

  const SettingsRadioGroupTile({
    super.key,
    required this.icon,
    required this.title,
    required this.options,
    required this.selectedValue,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 2),
        ...options.map((o) {
          final selected = selectedValue == o.$1;
          return Semantics(
            inMutuallyExclusiveGroup: true,
            selected: selected,
            button: true,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(BrainRadius.scale(10)),
                onTap: () {
                  HapticHelper.light();
                  onChanged(o.$1);
                },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      if (o.$3 != null) ...[
                        Icon(
                          o.$3,
                          size: 19,
                          color: selected
                              ? colors.accentText
                              : colors.textSecondary,
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Text(
                          o.$2,
                          style: TextStyle(
                            color: selected
                                ? colors.accentText
                                : colors.textPrimary,
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.w400,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      ExcludeSemantics(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: selected
                              ? Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: colors.accentText,
                                )
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
    final row = _SettingsRowFrame(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SettingsHeader(icon: icon, title: title),
          const SizedBox(height: 8),
          content,
        ],
      ),
    );
    if (_SettingsGroupScope.of(context)) return row;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: row,
    );
  }
}

/// Slider in the same open-row language as the rest of the settings.
class SettingsSliderTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String? minLabel;
  final String? maxLabel;
  final ValueChanged<double> onChanged;

  const SettingsSliderTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    this.minLabel,
    this.maxLabel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SettingsHeader(
          icon: icon,
          title: title,
          subtitle: subtitle,
          trailing: Text(
            valueLabel,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: 6),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: colors.accent,
            inactiveTrackColor: colors.border,
            thumbColor: colors.accent,
            overlayColor: colors.accent.withValues(alpha: 0.1),
          ),
          child: Slider(
            value: value.clamp(min, max).toDouble(),
            min: min,
            max: max,
            divisions: divisions,
            label: valueLabel,
            semanticFormatterCallback: (_) => valueLabel,
            onChanged: onChanged,
          ),
        ),
        if (minLabel != null || maxLabel != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  minLabel ?? '',
                  style: TextStyle(fontSize: 10.5, color: colors.textTertiary),
                ),
                Text(
                  maxLabel ?? '',
                  style: TextStyle(fontSize: 10.5, color: colors.textTertiary),
                ),
              ],
            ),
          ),
      ],
    );
    final row = _SettingsRowFrame(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: content,
    );
    if (_SettingsGroupScope.of(context)) return row;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: row,
    );
  }
}

/// Icon plus title (and optional subtitle) that heads every settings row.
class _SettingsHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const _SettingsHeader({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 24,
          child: Icon(icon, color: colors.textSecondary, size: 20),
        ),
        const SizedBox(width: 12),
        // A plain Text in a Row gets unbounded width and overflows as soon as
        // the title is longer than the free space (the German and Spanish
        // settings titles are). Expanded lets it wrap.
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 14.5,
                  height: 1.25,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle!,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}
