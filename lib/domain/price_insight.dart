/// Summary of the actual prices recorded for one normalized product name.
/// All monetary values are integer minor currency units (centavos/cents).
class PriceInsight {
  const PriceInsight({
    required this.normalizedName,
    required this.latestPriceMinor,
    required this.previousPriceMinor,
    required this.averagePriceMinor,
    required this.lowestPriceMinor,
    required this.highestPriceMinor,
    required this.observationCount,
    required this.lastObservedAt,
    required this.categoryId,
  });

  final String normalizedName;
  final int latestPriceMinor;
  final int? previousPriceMinor;
  final int averagePriceMinor;
  final int lowestPriceMinor;
  final int highestPriceMinor;
  final int observationCount;
  final DateTime lastObservedAt;
  final int? categoryId;

  bool get hasTrend => previousPriceMinor != null;
  int? get changeSincePreviousMinor => previousPriceMinor == null
      ? null
      : latestPriceMinor - previousPriceMinor!;
}
