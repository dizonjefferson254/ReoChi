/// A single line of OCR text with its visual size on the captured image.
class ProductNameLine {
  const ProductNameLine({required this.text, required this.height});

  final String text;
  final double height;
}

/// Suggests a likely product/brand name from OCR text without accepting it
/// automatically. Price, promotion, unit-price and barcode lines are ignored.
class ProductNameExtractor {
  ProductNameExtractor._();

  static final RegExp _letters = RegExp(r'[A-Za-z]{2,}');
  static final RegExp _barcode = RegExp(r'\d{7,}');
  static final RegExp _currencyOrPercent = RegExp(r'[₱$€£¥₹%]');
  static final RegExp _unitOrPromotion = RegExp(
    r'(?:/\s*(?:kg|g|100\s*g|pc|pcs|unit|units)\b|\bper\s+(?:100\s*)?(?:kg|g|pc|unit)|\b(?:save|discount|markdown|promo|special|off|buy\s+\d+\s+for|get\s+\d+)\b)',
    caseSensitive: false,
  );

  static const Set<String> _labelOnlyLines = {
    'PRICE',
    'OLD',
    'NEW',
    'NOW',
    'WAS',
    'REGULAR',
    'UNIT PRICE',
    'REGULAR PRICE',
    'OLD PRICE',
    'NEW PRICE',
    'SAVE',
    'DISCOUNT',
    'PROMO',
    'SPECIAL',
    'SALE',
    'OFF',
    'BUY',
    'GET',
    'BEST BEFORE',
    'EXPIRY',
    'EXP DATE',
    'SKU',
    'PRODUCT CODE',
    'NET WT',
    'WEIGHT',
    'SRP',
    'EACH',
  };

  /// Returns the best readable product-name line, or null if the OCR only
  /// found prices, promotional copy, labels, or non-name numeric text.
  static String? extract(Iterable<ProductNameLine> lines) {
    final candidates = <_NameCandidate>[];

    for (final line in lines) {
      final raw = line.text.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (raw.length < 3 || raw.length > 80) continue;
      if (_barcode.hasMatch(raw) || _unitOrPromotion.hasMatch(raw)) continue;

      // Shelf tags sometimes put the product and its price on one OCR line.
      // Remove the amount marker plus its nearby number before evaluating the
      // remaining text as a possible name.
      final nameText = raw
          .replaceAll(
            RegExp(
              r'(?:₱|\$|€|£|¥|₹|\b(?:PHP|USD|EUR|GBP|CAD|AUD|SGD|HKD|JPY|CNY|RMB)\b)\s*\d[\d,.]*',
              caseSensitive: false,
            ),
            ' ',
          )
          .replaceAll(
            RegExp(
              r'\d[\d,.]*\s*\b(?:PHP|USD|EUR|GBP|CAD|AUD|SGD|HKD|JPY|CNY|RMB)\b',
              caseSensitive: false,
            ),
            ' ',
          )
          .replaceAll(RegExp(r'\s+\d[\d,.]*[.,]\d{2}\s*$'), ' ')
          .replaceAll(RegExp(r'\s+\d{2,5}\s*$'), ' ')
          .replaceAll(
            RegExp(
              r'\b(?:old|new|now|was|regular|price)\b',
              caseSensitive: false,
            ),
            ' ',
          )
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      if (nameText.length < 3) continue;
      if (_currencyOrPercent.hasMatch(nameText)) continue;
      if (_unitOrPromotion.hasMatch(nameText)) continue;
      if (RegExp(
        r'\b\d+\s+for\s+\d+\b',
        caseSensitive: false,
      ).hasMatch(nameText))
        continue;

      final normalized = nameText
          .replaceAll(RegExp(r'^[\s:;,.|]+|[\s:;,.|]+$'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (normalized.isEmpty) continue;

      final upper = normalized.toUpperCase();
      if (_labelOnlyLines.contains(upper)) continue;

      // A price-only line will not contain a meaningful alphabetic token.
      final words = _letters
          .allMatches(normalized)
          .map((match) => match.group(0)!)
          .toList();
      if (words.isEmpty || words.length > 7) continue;

      // Ignore generic shelf-label copy even when a brand name is absent.
      final meaningfulWords = words
          .where((word) => !_labelOnlyLines.contains(word.toUpperCase()))
          .toList();
      if (meaningfulWords.isEmpty) continue;

      // Keep OCR's casing, but remove stray leading/trailing label punctuation.
      final value = normalized;
      final letterCount = _letters
          .allMatches(value)
          .fold<int>(0, (sum, match) => sum + match.group(0)!.length);
      final heightScore = line.height.isFinite
          ? line.height.clamp(0, 100).toDouble()
          : 0.0;
      final wordScore = words.length.clamp(1, 4).toDouble() * 7.0;
      final lengthScore = letterCount.clamp(2, 24).toDouble() * 0.7;
      candidates.add(
        _NameCandidate(
          value: value,
          score: heightScore * 1.2 + wordScore + lengthScore,
        ),
      );
    }

    if (candidates.isEmpty) return null;
    candidates.sort((a, b) => b.score.compareTo(a.score));
    return candidates.first.value;
  }
}

class _NameCandidate {
  const _NameCandidate({required this.value, required this.score});

  final String value;
  final double score;
}
