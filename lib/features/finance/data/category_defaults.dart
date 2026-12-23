// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../../../l10n/app_localizations.dart';
import '../../../models/finance_category_model.dart';

/// Localized seed data for the built-in finance categories. Kept in the data
/// layer so the provider is the only caller and presentation does not own it.
class FinanceCategoryDefaults {
  const FinanceCategoryDefaults._();

  static List<FinanceCategoryModel> localizedDefaults(AppLocalizations l10n) =>
      FinanceCategoryModel.defaults()
          .map(
            (category) => category.copyWith(
              name:
                  localizedDefaultCategoryName(category.id, l10n) ??
                  category.name,
            ),
          )
          .toList();

  static String? localizedDefaultCategoryName(
    String id,
    AppLocalizations l10n,
  ) => switch (id) {
    'cat_income_salary' => l10n.defaultCategorySalary,
    'cat_income_freelance' => l10n.defaultCategoryFreelance,
    'cat_income_investment' => l10n.defaultCategoryInvestment,
    'cat_income_other' => l10n.defaultCategoryOtherIncome,
    'cat_expense_food' => l10n.defaultCategoryFood,
    'cat_expense_transport' => l10n.defaultCategoryTransport,
    'cat_expense_housing' => l10n.defaultCategoryHousing,
    'cat_expense_utilities' => l10n.defaultCategoryUtilities,
    'cat_expense_entertainment' => l10n.defaultCategoryEntertainment,
    'cat_expense_health' => l10n.defaultCategoryHealth,
    'cat_expense_education' => l10n.defaultCategoryEducation,
    'cat_expense_shopping' => l10n.defaultCategoryShopping,
    'cat_expense_insurance' => l10n.defaultCategoryInsurance,
    'cat_expense_services' => l10n.defaultCategoryMaintenance,
    'cat_expense_other' => l10n.defaultCategoryOtherExpense,
    _ => null,
  };
}
