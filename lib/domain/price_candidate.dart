/// A price read from one OCR line.
///
/// [priceMinor] is always stored in integer minor currency units (centavos).
/// Candidates are never accepted automatically; the user must tap one.
class PriceCandidate {
  const PriceCandidate({
    required this.rawText,
    required this.priceMinor,
    required this.boundingBoxHeight,
    required this.rankScore,
    required this.warnings,
  });

  final String rawText;
  final int priceMinor;
  final double boundingBoxHeight;
  final int rankScore;
  final List<String> warnings;

  bool get isFlagged => warnings.isNotEmpty;

  String get warningLabel => warnings.join(' · ');
}
