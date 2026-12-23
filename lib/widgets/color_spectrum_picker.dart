// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';

/// Opens the full-spectrum picker used by every colour selector in the app.
/// Returns the chosen colour, or null when the sheet is dismissed.
Future<Color?> showColorSpectrumSheet(
  BuildContext context, {
  required Color initialColor,
  String? title,
}) {
  final colors = BrainColors.of(context);
  final l10n = AppLocalizations.of(context);
  return showModalBottomSheet<Color>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _ColorSpectrumSheet(
      initialColor: initialColor,
      title: title ?? l10n.color,
      colors: colors,
      l10n: l10n,
    ),
  );
}

/// Preset swatches plus a rainbow swatch that opens [showColorSpectrumSheet],
/// so any RGB colour is reachable from every picker.
class ColorChoicePicker extends StatelessWidget {
  final List<int> values;
  final int selectedValue;
  final ValueChanged<int> onChanged;

  /// Some stores keep a raw colour while the swatch should preview the colour
  /// the user actually sees (notes derive a pastel paper from it).
  final Color Function(int value)? displayColor;
  final double size;
  final String? title;

  /// False when nothing is chosen yet (for example dynamic accent colour), so
  /// no swatch, including the custom one, is painted as selected.
  final bool hasSelection;

  const ColorChoicePicker({
    super.key,
    required this.values,
    required this.selectedValue,
    required this.onChanged,
    this.displayColor,
    this.size = 40,
    this.title,
    this.hasSelection = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final isCustom = hasSelection && !values.contains(selectedValue);
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final value in values)
          _swatch(
            context,
            colors,
            value: value,
            color: displayColor?.call(value) ?? Color(value),
            selected: hasSelection && value == selectedValue,
            onTap: () => onChanged(value),
          ),
        _customSwatch(context, colors, isCustom),
      ],
    );
  }

  Widget _swatch(
    BuildContext context,
    BrainColors colors, {
    required int value,
    required Color color,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    return Semantics(
      button: true,
      selected: selected,
      label: AppLocalizations.of(context).goalChooseColor,
      child: GestureDetector(
        key: ValueKey('color-choice-$value'),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected
                  ? colors.accent
                  : (isLight ? Colors.black26 : Colors.white24),
              width: selected ? 3 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: colors.accent.withValues(alpha: 0.35),
                      blurRadius: 8,
                    ),
                  ]
                : null,
          ),
          child: selected
              ? Icon(
                  Icons.check_rounded,
                  size: size * 0.45,
                  color: BrainColors.readableOn(color),
                )
              : null,
        ),
      ),
    );
  }

  Widget _customSwatch(
    BuildContext context,
    BrainColors colors,
    bool isCustom,
  ) {
    final customColor = isCustom ? Color(selectedValue) : null;
    return Semantics(
      button: true,
      selected: isCustom,
      label: AppLocalizations.of(context).goalChooseColor,
      child: GestureDetector(
        key: const ValueKey('color-choice-custom'),
        onTap: () async {
          final picked = await showColorSpectrumSheet(
            context,
            initialColor: customColor ?? Color(selectedValue),
            title: title,
          );
          if (picked != null) onChanged(picked.toARGB32());
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: customColor,
            gradient: customColor == null
                ? const SweepGradient(
                    colors: [
                      Color(0xFFFF0000),
                      Color(0xFFFFFF00),
                      Color(0xFF00FF00),
                      Color(0xFF00FFFF),
                      Color(0xFF0000FF),
                      Color(0xFFFF00FF),
                      Color(0xFFFF0000),
                    ],
                  )
                : null,
            border: Border.all(
              color: isCustom ? colors.accent : Colors.white30,
              width: isCustom ? 3 : 1,
            ),
            boxShadow: isCustom
                ? [
                    BoxShadow(
                      color: colors.accent.withValues(alpha: 0.35),
                      blurRadius: 8,
                    ),
                  ]
                : null,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.palette_rounded,
                size: size * 0.48,
                color: customColor == null
                    ? Colors.white
                    : BrainColors.readableOn(customColor),
                shadows: customColor == null
                    ? const [Shadow(color: Colors.black54, blurRadius: 3)]
                    : null,
              ),
              if (isCustom)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: size * 0.36,
                    height: size * 0.36,
                    decoration: BoxDecoration(
                      color: colors.accent,
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.surface, width: 1.5),
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      size: size * 0.24,
                      color: colors.onAccent,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small rainbow button for pickers that lay their swatches out by hand.
class SpectrumSwatch extends StatelessWidget {
  final Color initialColor;
  final ValueChanged<Color> onChanged;
  final double size;
  final String? title;

  const SpectrumSwatch({
    super.key,
    required this.initialColor,
    required this.onChanged,
    this.size = 32,
    this.title,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Semantics(
      button: true,
      label: AppLocalizations.of(context).goalChooseColor,
      child: GestureDetector(
        onTap: () async {
          final picked = await showColorSpectrumSheet(
            context,
            initialColor: initialColor,
            title: title,
          );
          if (picked != null) onChanged(picked);
        },
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const SweepGradient(
              colors: [
                Color(0xFFFF0000),
                Color(0xFFFFFF00),
                Color(0xFF00FF00),
                Color(0xFF00FFFF),
                Color(0xFF0000FF),
                Color(0xFFFF00FF),
                Color(0xFFFF0000),
              ],
            ),
            border: Border.all(color: colors.border),
          ),
          child: Icon(
            Icons.palette_rounded,
            size: size * 0.52,
            color: Colors.white,
            shadows: const [Shadow(color: Colors.black54, blurRadius: 3)],
          ),
        ),
      ),
    );
  }
}

/// Saturation/value surface plus a hue bar: every colour the sRGB gamut can
/// show is reachable by dragging.
class ColorSpectrumField extends StatelessWidget {
  final HSVColor value;
  final ValueChanged<HSVColor> onChanged;

  const ColorSpectrumField({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            const height = 160.0;
            final width = constraints.maxWidth;

            void update(Offset position) {
              onChanged(
                value
                    .withSaturation((position.dx / width).clamp(0.0, 1.0))
                    .withValue((1 - position.dy / height).clamp(0.0, 1.0)),
              );
            }

            final thumb = Offset(
              value.saturation * width,
              (1 - value.value) * height,
            );
            return GestureDetector(
              key: const ValueKey('color-spectrum-sv'),
              behavior: HitTestBehavior.opaque,
              onTapDown: (details) => update(details.localPosition),
              onPanDown: (details) => update(details.localPosition),
              onPanUpdate: (details) => update(details.localPosition),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: width,
                  height: height,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _SaturationValuePainter(hue: value.hue),
                        ),
                      ),
                      Positioned(
                        left: (thumb.dx - 10).clamp(0.0, width - 20),
                        top: (thumb.dy - 10).clamp(0.0, height - 20),
                        child: IgnorePointer(
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  blurRadius: 4,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 26,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final hueColor = HSVColor.fromAHSV(1, value.hue, 1, 1).toColor();

              void update(double dx) =>
                  onChanged(value.withHue((dx / width).clamp(0.0, 1.0) * 360));

              return GestureDetector(
                key: const ValueKey('color-spectrum-hue'),
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) => update(details.localPosition.dx),
                onPanDown: (details) => update(details.localPosition.dx),
                onPanUpdate: (details) => update(details.localPosition.dx),
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Container(
                      height: 14,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(7),
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFFFF0000),
                            Color(0xFFFFFF00),
                            Color(0xFF00FF00),
                            Color(0xFF00FFFF),
                            Color(0xFF0000FF),
                            Color(0xFFFF00FF),
                            Color(0xFFFF0000),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: (value.hue / 360 * width - 11).clamp(
                        0.0,
                        width - 22,
                      ),
                      child: IgnorePointer(
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: hueColor,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.45),
                                blurRadius: 4,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ColorSpectrumSheet extends StatefulWidget {
  final Color initialColor;
  final String title;
  final BrainColors colors;
  final AppLocalizations l10n;

  const _ColorSpectrumSheet({
    required this.initialColor,
    required this.title,
    required this.colors,
    required this.l10n,
  });

  @override
  State<_ColorSpectrumSheet> createState() => _ColorSpectrumSheetState();
}

class _ColorSpectrumSheetState extends State<_ColorSpectrumSheet> {
  late HSVColor _color;

  @override
  void initState() {
    super.initState();
    _color = HSVColor.fromColor(widget.initialColor);
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final picked = _color.toColor();
    final hex =
        '#'
        '${(picked.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                widget.title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: picked,
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.border),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    hex,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ColorSpectrumField(
                value: _color,
                onChanged: (value) => setState(() => _color = value),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(widget.l10n.cancel),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, picked),
                    child: Text(widget.l10n.apply),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SaturationValuePainter extends CustomPainter {
  final double hue;

  const _SaturationValuePainter({required this.hue});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()..color = HSVColor.fromAHSV(1, hue, 1, 1).toColor(),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Colors.white, Colors.white.withValues(alpha: 0)],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _SaturationValuePainter oldDelegate) =>
      oldDelegate.hue != hue;
}
