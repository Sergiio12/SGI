// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../config/design/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../models/finance_asset.dart';
import '../../../../providers/finance_provider.dart';
import '../../../../providers/settings_provider.dart';
import '../../../../utils/format_prefs.dart';
import '../../../../widgets/field_error_text.dart';
import 'asset_kind_ui.dart';
import 'finance_dialog_common.dart';

class AssetDialog extends StatefulWidget {
  final FinanceProvider provider;
  final FinanceAsset? asset;

  const AssetDialog({super.key, required this.provider, this.asset});

  @override
  State<AssetDialog> createState() => _AssetDialogState();
}

class _AssetFormSnapshot {
  final String name;
  final AssetKind kind;
  final String place;
  final String amount;
  final String notes;

  const _AssetFormSnapshot({
    required this.name,
    required this.kind,
    required this.place,
    required this.amount,
    required this.notes,
  });

  @override
  bool operator ==(Object other) =>
      other is _AssetFormSnapshot &&
      other.name == name &&
      other.kind == kind &&
      other.place == place &&
      other.amount == amount &&
      other.notes == notes;

  @override
  int get hashCode => Object.hash(name, kind, place, amount, notes);
}

class _AssetDialogState extends State<AssetDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _placeController;
  late final TextEditingController _amountController;
  late final TextEditingController _notesController;
  late AssetKind _kind;
  _AssetFormSnapshot? _initialSnapshot;
  bool _lastDirty = false;
  bool _isSaving = false;
  String? _nameError;
  String? _amountError;
  final GlobalKey _nameFieldKey = GlobalKey();
  final GlobalKey _amountFieldKey = GlobalKey();

  bool get _hasUnsavedChanges =>
      _initialSnapshot != null && _currentSnapshot != _initialSnapshot;

  _AssetFormSnapshot get _currentSnapshot => _AssetFormSnapshot(
    name: _nameController.text,
    kind: _kind,
    place: _placeController.text,
    amount: _amountController.text,
    notes: _notesController.text,
  );

  void _onFieldChanged() {
    final dirty = _hasUnsavedChanges;
    if (dirty || _lastDirty) {
      _lastDirty = dirty;
      if (_nameController.text.trim().isNotEmpty) _nameError = null;
      _amountError = null;
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    final asset = widget.asset;
    _nameController = TextEditingController(text: asset?.name ?? '');
    _placeController = TextEditingController(text: asset?.place ?? '');
    _amountController = TextEditingController(
      text: asset != null ? _amountText(asset.amount) : '',
    );
    _notesController = TextEditingController(text: asset?.notes ?? '');
    _kind = asset?.kind ?? AssetKind.bank;
    for (final controller in [
      _nameController,
      _placeController,
      _amountController,
      _notesController,
    ]) {
      controller.addListener(_onFieldChanged);
    }
    _initialSnapshot = _currentSnapshot;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _placeController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  /// Lossless text for the input: showing `1234.56` as `1235` would rewrite
  /// the holding on the next save.
  static String _amountText(double value) {
    if (!value.isFinite || value <= 0) return '';
    return value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  Future<bool> _onWillPop() async {
    if (!_hasUnsavedChanges) return true;
    return confirmDiscardChanges(context);
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final l10n = AppLocalizations.of(context);
    final name = _nameController.text.trim();
    final amount = FormatPrefs.parseMoney(_amountController.text);
    if (name.isEmpty) {
      setState(() => _nameError = l10n.financeCategoryNameEmpty);
      revealValidationError(_nameFieldKey);
      return;
    }
    if (amount == null || amount <= 0) {
      setState(() => _amountError = l10n.financeInvalidAmount);
      revealValidationError(_amountFieldKey);
      return;
    }

    setState(() => _isSaving = true);
    final result = widget.asset == null
        ? await widget.provider.addAsset(
            name: name,
            kind: _kind,
            place: _placeController.text,
            amount: amount,
            notes: _notesController.text,
          )
        : await widget.provider.updateAsset(
            widget.asset!.copyWith(
              name: name,
              kind: _kind,
              place: _placeController.text,
              amount: amount,
              notes: _notesController.text,
            ),
          );
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (!result.isSuccess) return;

    _initialSnapshot = _currentSnapshot;
    Navigator.pop(context);
  }

  OutlineInputBorder _border(
    BrainColors colors,
    Color color, [
    double width = 1,
  ]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color, width: width),
  );

  InputDecoration _decoration({
    required String hintText,
    required IconData icon,
    String? errorText,
  }) {
    final colors = BrainColors.of(context);
    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(color: colors.textTertiary, fontSize: 14),
      prefixIcon: Icon(icon, size: 18, color: colors.textTertiary),
      filled: true,
      fillColor: colors.surface,
      border: _border(colors, colors.border),
      enabledBorder: _border(colors, colors.border),
      focusedBorder: _border(colors, colors.blue, 2),
      errorBorder: validationErrorBorder(context),
      focusedErrorBorder: validationErrorBorder(context, width: 2),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      error: errorText == null ? null : fieldErrorText(context, errorText),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final currencySymbol = context.watch<SettingsProvider>().currencySymbol;
    final editing = widget.asset != null;

    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) Navigator.pop(context);
      },
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 24,
                    decoration: BoxDecoration(
                      color: _kind.color(colors),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      editing
                          ? l10n.financePatrimonyEdit
                          : l10n.financePatrimonyAdd,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      color: colors.textSecondary,
                      size: 20,
                    ),
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).closeButtonTooltip,
                    onPressed: () => Navigator.maybePop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              KeyedSubtree(
                key: _nameFieldKey,
                child: TextField(
                  selectAllOnFocus: false,
                  controller: _nameController,
                  textInputAction: TextInputAction.next,
                  maxLength: 60,
                  maxLengthEnforcement: MaxLengthEnforcement.enforced,
                  style: TextStyle(color: colors.textPrimary, fontSize: 14),
                  decoration:
                      _decoration(
                        hintText: l10n.financePatrimonyNameHint,
                        icon: Icons.label_outline_rounded,
                        errorText: _nameError,
                      ).copyWith(
                        labelText: l10n.financePatrimonyName,
                        counterText: '',
                      ),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<AssetKind>(
                initialValue: _kind,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: l10n.financePatrimonyKind,
                  filled: true,
                  fillColor: colors.surface,
                  border: _border(colors, colors.border),
                  enabledBorder: _border(colors, colors.border),
                  focusedBorder: _border(colors, colors.blue, 2),
                ),
                items: AssetKind.values
                    .map(
                      (kind) => DropdownMenuItem(
                        value: kind,
                        child: Row(
                          children: [
                            Icon(
                              kind.icon,
                              size: 18,
                              color: kind.color(colors),
                            ),
                            const SizedBox(width: 8),
                            Text(kind.label(l10n)),
                          ],
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _kind = value);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                selectAllOnFocus: false,
                controller: _placeController,
                textInputAction: TextInputAction.next,
                maxLength: 80,
                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                style: TextStyle(color: colors.textPrimary, fontSize: 14),
                decoration:
                    _decoration(
                      hintText: l10n.financePatrimonyPlaceHint,
                      icon: Icons.place_outlined,
                    ).copyWith(
                      labelText: l10n.financePatrimonyPlace,
                      counterText: '',
                    ),
              ),
              const SizedBox(height: 12),
              KeyedSubtree(
                key: _amountFieldKey,
                child: TextField(
                  selectAllOnFocus: false,
                  controller: _amountController,
                  textInputAction: TextInputAction.next,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: InputDecoration(
                    hintText: '0.00',
                    hintStyle: TextStyle(
                      color: colors.textTertiary,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                    labelText: l10n.financeAmount,
                    prefixText: '$currencySymbol ',
                    prefixStyle: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                    filled: true,
                    fillColor: colors.surface,
                    border: _border(colors, colors.border),
                    enabledBorder: _border(colors, colors.border),
                    focusedBorder: _border(colors, colors.blue, 2),
                    errorBorder: validationErrorBorder(context),
                    focusedErrorBorder: validationErrorBorder(
                      context,
                      width: 2,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                    error: fieldErrorText(context, _amountError),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                selectAllOnFocus: false,
                controller: _notesController,
                maxLines: 2,
                maxLength: 300,
                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                style: TextStyle(color: colors.textPrimary, fontSize: 14),
                decoration: _decoration(
                  hintText: l10n.financeNotesOptional,
                  icon: Icons.notes_rounded,
                ).copyWith(counterText: ''),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _isSaving ? null : _save,
                  child: Text(editing ? l10n.financeUpdate : l10n.financeAdd),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
