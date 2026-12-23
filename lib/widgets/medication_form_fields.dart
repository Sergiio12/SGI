// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../models/medication.dart';
import 'app_text_form_field.dart';

/// Shared chrome for the intake and treatment-plan forms. Both forms ask for
/// the same name, kind, dose, method and notes; keeping those fields here
/// avoids two copies drifting apart.
class MedicationFormScaffold extends StatelessWidget {
  const MedicationFormScaffold({
    super.key,
    required this.formKey,
    required this.children,
  });

  final GlobalKey<FormState> formKey;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      ),
    );
  }
}

class MedicationFormHeader extends StatelessWidget {
  const MedicationFormHeader({
    super.key,
    required this.icon,
    required this.title,
    required this.onClose,
  });

  final IconData icon;
  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Column(
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: colors.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: colors.green.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 20, color: colors.green),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ),
            IconButton(
              onPressed: onClose,
              tooltip: AppLocalizations.of(context).cancel,
              icon: Icon(Icons.close_rounded, color: colors.textSecondary),
            ),
          ],
        ),
      ],
    );
  }
}

class MedicationNameField extends StatelessWidget {
  const MedicationNameField({
    super.key,
    required this.controller,
    required this.label,
    required this.requiredMessage,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String label;
  final String requiredMessage;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return AppTextFormField(
      controller: controller,
      autofocus: autofocus,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(labelText: label, isDense: true),
      validator: (value) =>
          (value ?? '').trim().isEmpty ? requiredMessage : null,
    );
  }
}

class MedicationKindChips extends StatelessWidget {
  const MedicationKindChips({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final MedicationKind selected;
  final ValueChanged<MedicationKind> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final labels = {
      MedicationKind.medication: l10n.medicationTypeMedication,
      MedicationKind.supplement: l10n.medicationTypeSupplement,
      MedicationKind.other: l10n.medicationTypeOther,
    };
    return _MedicationChoiceChips<MedicationKind>(
      labels: labels,
      selected: selected,
      onChanged: onChanged,
    );
  }
}

class MedicationMethodChips extends StatelessWidget {
  const MedicationMethodChips({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final MedicationMethod selected;
  final ValueChanged<MedicationMethod> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final labels = {
      MedicationMethod.oral: l10n.medicationMethodOral,
      MedicationMethod.injection: l10n.medicationMethodInjection,
      MedicationMethod.topical: l10n.medicationMethodTopical,
      MedicationMethod.inhaled: l10n.medicationMethodInhaled,
      MedicationMethod.other: l10n.medicationMethodOther,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.medicationMethod,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: colors.textTertiary,
          ),
        ),
        const SizedBox(height: 8),
        _MedicationChoiceChips<MedicationMethod>(
          labels: labels,
          selected: selected,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _MedicationChoiceChips<T> extends StatelessWidget {
  const _MedicationChoiceChips({
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final Map<T, String> labels;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in labels.entries)
          ChoiceChip(
            label: Text(entry.value),
            selected: selected == entry.key,
            onSelected: (_) => onChanged(entry.key),
          ),
      ],
    );
  }
}

class MedicationDoseField extends StatelessWidget {
  const MedicationDoseField({super.key, required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      selectAllOnFocus: false,
      controller: controller,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: AppLocalizations.of(context).medicationDose,
        isDense: true,
      ),
    );
  }
}

class MedicationNotesField extends StatelessWidget {
  const MedicationNotesField({super.key, required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      selectAllOnFocus: false,
      controller: controller,
      minLines: 2,
      maxLines: 4,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        labelText: AppLocalizations.of(context).notes,
        alignLabelWithHint: true,
        isDense: true,
      ),
    );
  }
}

class MedicationFormActions extends StatelessWidget {
  const MedicationFormActions({
    super.key,
    required this.onCancel,
    required this.onSave,
  });

  final VoidCallback onCancel;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: onCancel,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(l10n.cancel),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: FilledButton(
            onPressed: onSave,
            style: FilledButton.styleFrom(
              backgroundColor: colors.green,
              foregroundColor: BrainColors.readableOn(colors.green),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(l10n.save),
          ),
        ),
      ],
    );
  }
}
