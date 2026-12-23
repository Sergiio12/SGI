// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../../../models/finance_transaction.dart';
import '../../../../providers/finance_provider.dart';

/// Flutter-facing helpers for categories (icons). Kept out of the domain model
/// and out of the provider.
class FinanceCategoryUi {
  const FinanceCategoryUi._();

  static IconData iconData(String iconName) {
    const icons = {
      "attach_money": Icons.attach_money,
      "laptop": Icons.laptop,
      "trending_up": Icons.trending_up,
      "payments": Icons.payments,
      "restaurant": Icons.restaurant,
      "directions_car": Icons.directions_car,
      "home": Icons.home,
      "bolt": Icons.bolt,
      "movie": Icons.movie,
      "local_hospital": Icons.local_hospital,
      "school": Icons.school,
      "shopping_bag": Icons.shopping_bag,
      "security": Icons.security,
      "handyman": Icons.handyman,
      "inventory_2": Icons.inventory_2,
      "sports_esports": Icons.sports_esports,
      "checkroom": Icons.checkroom,
      "flight": Icons.flight,
      "music_note": Icons.music_note,
      "coffee": Icons.coffee,
    };
    return icons[iconName] ?? Icons.category;
  }
}

/// Presentation-only category colour/icon lookups over [FinanceProvider].
extension FinanceCategoryPresentation on FinanceProvider {
  Color getCategoryColor(String name, {String? categoryId}) {
    final cat = categoryById(categoryId) ?? getCategoryByName(name);
    if (cat != null) return Color(cat.colorValue);
    return name == 'Salario' ||
            name == 'Freelance' ||
            name == 'Inversion' ||
            name == 'Inversión' ||
            name == 'Otro ingreso'
        ? const Color(0xFF22C55E)
        : const Color(0xFFEF4444);
  }

  IconData getCategoryIcon(String name, {String? categoryId}) {
    final cat = categoryById(categoryId) ?? getCategoryByName(name);
    if (cat != null) return FinanceCategoryUi.iconData(cat.icon);
    return Icons.category_rounded;
  }

  Color transactionCategoryColor(FinanceTransaction t) {
    final category = categoryForTransaction(t);
    if (category != null) return Color(category.colorValue);
    return getCategoryColor(t.category, categoryId: t.categoryId);
  }

  IconData transactionCategoryIcon(FinanceTransaction t) {
    final category = categoryForTransaction(t);
    if (category != null) return FinanceCategoryUi.iconData(category.icon);
    return getCategoryIcon(t.category, categoryId: t.categoryId);
  }
}
