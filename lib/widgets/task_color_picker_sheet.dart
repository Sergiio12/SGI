// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';
import 'color_spectrum_picker.dart';

/// Full colour sheet used from a task. Returns any chosen colour as an ARGB
/// int, 0 for "automatic" (follow priority), or null when dismissed.
Future<int?> showTaskColorPickerSheet(
  BuildContext context, {
  required int selectedValue,
}) {
  final colors = BrainColors.of(context);
  final l10n = AppLocalizations.of(context);
  final initial = selectedValue == 0
      ? HSVColor.fromColor(colors.accent)
      : HSVColor.fromColor(Color(selectedValue));
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: colors.surface,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _TaskColorPicker(
      colors: colors,
      l10n: l10n,
      initial: initial,
      selectedAutomatic: selectedValue == 0,
    ),
  );
}

class _TaskColorPicker extends StatefulWidget {
  final BrainColors colors;
  final AppLocalizations l10n;
  final HSVColor initial;
  final bool selectedAutomatic;

  const _TaskColorPicker({
    required this.colors,
    required this.l10n,
    required this.initial,
    required this.selectedAutomatic,
  });

  @override
  State<_TaskColorPicker> createState() => _TaskColorPickerState();
}

class _TaskColorPickerState extends State<_TaskColorPicker> {
  late HSVColor _color;
  late bool _automatic;

  @override
  void initState() {
    super.initState();
    _color = widget.initial;
    _automatic = widget.selectedAutomatic;
  }

  Color get _preview =>
      _automatic ? widget.colors.textTertiary : _color.toColor();

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final l10n = widget.l10n;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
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
              l10n.taskColor,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: _preview,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.border),
                  ),
                  child: _automatic
                      ? Icon(
                          Icons.auto_awesome_rounded,
                          color: colors.textSecondary,
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _automatic
                        ? l10n.taskCardColorPriority
                        : '#${_color.toColor().toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}',
                    style: TextStyle(fontSize: 13, color: colors.textSecondary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Opacity(
              opacity: _automatic ? 0.4 : 1,
              child: IgnorePointer(
                ignoring: _automatic,
                child: ColorSpectrumField(
                  value: _color,
                  onChanged: (value) => setState(() => _color = value),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                ChoiceChip(
                  label: Text(l10n.taskCardColorPriority),
                  selected: _automatic,
                  onSelected: (v) => setState(() => _automatic = true),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(l10n.taskCardColorCustom),
                  selected: !_automatic,
                  onSelected: (v) => setState(() => _automatic = false),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(l10n.cancel),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () => Navigator.pop(
                    context,
                    _automatic ? 0 : _color.toColor().toARGB32(),
                  ),
                  child: Text(l10n.save),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
