import 'package:flutter_test/flutter_test.dart';
import 'package:cart_buddy/domain/budget_calculator.dart';

void main() {
  group('calculateBudget', () {
    test('counts only actual prices for items already in cart', () {
      final result = calculateBudget(
        budgetMinor: 100000,
        lines: const [
          BudgetLine(quantity: 2, inCart: true, actualPriceMinor: 1250),
          BudgetLine(quantity: 3, inCart: false, plannedPriceMinor: 800),
          BudgetLine(quantity: 1, inCart: true, actualPriceMinor: null),
        ],
      );

      expect(result.spentMinor, 2500);
      expect(result.remainingMinor, 97500);
      expect(result.plannedNotInCartMinor, 2400);
      expect(result.whatIfMinor, 4900);
    });

    test('includes centavo amounts in actual and projected totals', () {
      final result = calculateBudget(
        budgetMinor: 10000,
        lines: const [
          BudgetLine(quantity: 2, inCart: true, actualPriceMinor: 45),
          BudgetLine(quantity: 3, inCart: false, plannedPriceMinor: 5),
        ],
      );

      expect(result.spentMinor, 90);
      expect(result.plannedNotInCartMinor, 15);
      expect(result.whatIfMinor, 105);
      expect(result.remainingMinor, 9910);
    });

    test('flags the 80 percent warning threshold', () {
      final result = calculateBudget(
        budgetMinor: 10000,
        lines: const [
          BudgetLine(quantity: 1, inCart: true, actualPriceMinor: 8000),
        ],
      );

      expect(result.progress, 0.8);
      expect(result.isAtWarningLevel, isTrue);
      expect(result.isOverBudget, isFalse);
    });

    test('reports how far over budget the trip is', () {
      final result = calculateBudget(
        budgetMinor: 10000,
        lines: const [
          BudgetLine(quantity: 2, inCart: true, actualPriceMinor: 6500),
        ],
      );

      expect(result.spentMinor, 13000);
      expect(result.remainingMinor, -3000);
      expect(result.overByMinor, 3000);
      expect(result.progress, 1.0);
      expect(result.isOverBudget, isTrue);
    });

    test('handles a zero budget without division errors', () {
      final empty = calculateBudget(budgetMinor: 0, lines: const []);
      final spent = calculateBudget(
        budgetMinor: 0,
        lines: const [
          BudgetLine(quantity: 1, inCart: true, actualPriceMinor: 50),
        ],
      );

      expect(empty.progress, 0);
      expect(empty.isOverBudget, isFalse);
      expect(spent.progress, 1);
      expect(spent.isOverBudget, isTrue);
    });

    test('rejects invalid quantity and negative budget', () {
      expect(
        () => calculateBudget(
          budgetMinor: 1000,
          lines: const [
            BudgetLine(quantity: 0, inCart: true, actualPriceMinor: 100),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => calculateBudget(budgetMinor: -1, lines: const []),
        throwsArgumentError,
      );
    });
  });
}
