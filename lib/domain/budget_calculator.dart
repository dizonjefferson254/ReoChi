import 'money.dart';

/// Minimal value object so budget calculations can be tested independently
/// from Drift-generated database classes.
class BudgetLine {
  const BudgetLine({
    required this.quantity,
    required this.inCart,
    this.actualPriceMinor,
    this.plannedPriceMinor,
  });

  final int quantity;
  final bool inCart;
  final int? actualPriceMinor;
  final int? plannedPriceMinor;
}

class BudgetSnapshot {
  const BudgetSnapshot({
    required this.budgetMinor,
    required this.spentMinor,
    required this.remainingMinor,
    required this.plannedNotInCartMinor,
    required this.whatIfMinor,
    required this.progress,
  });

  final int budgetMinor;
  final int spentMinor;
  final int remainingMinor;
  final int plannedNotInCartMinor;
  final int whatIfMinor;
  final double progress;

  bool get isOverBudget => spentMinor > budgetMinor;
  bool get isAtWarningLevel =>
      !isOverBudget && budgetMinor > 0 && progress >= 0.8;
  int get overByMinor => isOverBudget ? spentMinor - budgetMinor : 0;
}

BudgetSnapshot calculateBudget({
  required int budgetMinor,
  required Iterable<BudgetLine> lines,
}) {
  if (budgetMinor < 0) {
    throw ArgumentError.value(
      budgetMinor,
      'budgetMinor',
      'Must not be negative.',
    );
  }

  var spent = 0;
  var planned = 0;

  for (final line in lines) {
    if (line.quantity < 1) {
      throw ArgumentError.value(
        line.quantity,
        'quantity',
        'Must be at least 1.',
      );
    }

    if (line.inCart) {
      final unitPrice = line.actualPriceMinor;
      if (unitPrice != null) {
        spent = Money.addMinorUnits(
          spent,
          Money.multiplyMinorUnits(unitPrice, line.quantity),
        );
      }
    } else {
      final unitPrice = line.plannedPriceMinor;
      if (unitPrice != null) {
        planned = Money.addMinorUnits(
          planned,
          Money.multiplyMinorUnits(unitPrice, line.quantity),
        );
      }
    }
  }

  final remaining = budgetMinor - spent;
  final whatIf = Money.addMinorUnits(spent, planned);
  final progress = budgetMinor == 0
      ? (spent > 0 ? 1.0 : 0.0)
      : (spent / budgetMinor).clamp(0.0, 1.0).toDouble();

  return BudgetSnapshot(
    budgetMinor: budgetMinor,
    spentMinor: spent,
    remainingMinor: remaining,
    plannedNotInCartMinor: planned,
    whatIfMinor: whatIf,
    progress: progress,
  );
}
