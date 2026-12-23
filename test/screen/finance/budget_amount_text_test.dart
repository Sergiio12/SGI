// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/features/finance/presentation/widgets/budget_dialog.dart';

void main() {
  test('budget input text keeps cents', () {
    expect(budgetAmountText(1234.56), '1234.56');
  });

  test('budget input text omits trailing zero decimals', () {
    expect(budgetAmountText(1235.0), '1235');
    expect(budgetAmountText(0.5), '0.5');
  });

  test('an empty budget is an empty field', () {
    expect(budgetAmountText(0), '');
    expect(budgetAmountText(-1), '');
  });
}
