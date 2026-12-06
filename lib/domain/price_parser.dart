import 'dart:math' as math;

import 'money.dart';
import 'price_candidate.dart';

/// Converts OCR text lines into ranked, user-selectable price candidates.
///
/// It intentionally does not guess which number is the actual shelf price.
/// Currency markers, two decimal places and larger OCR text raise the rank;
/// unit prices, promotional percentages and tiny text lower it or flag it.
class PriceParser {
  PriceParser._();

  static final RegExp _numberPattern = RegExp(
    // Include OCR tokens that begin with a decimal separator, such as `.45`.
    // Without this alternative, the parser would read `.45` as `45` pesos.
    r'\d[\d,.]*\d|\d|[.,]\d{1,2}',
  );
  static final RegExp _unitPattern = RegExp(
    r'(?:/\s*(?:kg|kilo(?:gram)?s?|g|grams?|100\s*g|pc|pcs|piece|pieces|unit|units)\b|\bper\s+(?:100\s*)?(?:kg|kilo(?:gram)?s?|g|grams?|pc|pcs|piece|pieces|unit|units)\b)',
    caseSensitive: false,
  );
  static final RegExp _promoWordPattern = RegExp(
    r'\b(?:save|less|discount|markdown|promo|special|off)\b',
    caseSensitive: false,
  );
  static final RegExp _bundlePattern = RegExp(
    r'\bbuy\s+(\d+)\s+for\s+([\d,.]+)',
    caseSensitive: false,
  );

  /// [text] is the OCR line. [surroundingText] can contain the parent OCR
  /// block when a unit label is on a nearby line. [boundingBoxHeight] is the
  /// OCR line's height in source-image pixels.
  static List<PriceCandidate> parse(
    String text, {
    double boundingBoxHeight = 24,
    String? surroundingText,
  }) {
    if (text.trim().isEmpty) return const [];

    final output = <PriceCandidate>[];
    final bundleMatch = _bundlePattern.firstMatch(text);

    // RegExpMatch exposes start/end for the whole match, not for individual
    // capture groups. Calculate the capture ranges from the matched text so
    // the bundle quantity can be excluded and the bundle amount can be flagged.
    int? bundleQuantityStart;
    int? bundleQuantityEnd;
    int? bundlePriceStart;
    int? bundlePriceEnd;

    if (bundleMatch != null) {
      final completeBundle = bundleMatch.group(0)!;
      final quantity = bundleMatch.group(1)!;
      final amount = bundleMatch.group(2)!;
      final quantityOffset = completeBundle.indexOf(quantity);
      final amountOffset = completeBundle.indexOf(
        amount,
        quantityOffset + quantity.length,
      );

      if (quantityOffset >= 0) {
        bundleQuantityStart = bundleMatch.start + quantityOffset;
        bundleQuantityEnd = bundleQuantityStart + quantity.length;
      }
      if (amountOffset >= 0) {
        bundlePriceStart = bundleMatch.start + amountOffset;
        bundlePriceEnd = bundlePriceStart + amount.length;
      }
    }

    for (final match in _numberPattern.allMatches(text)) {
      final raw = match.group(0)!;
      final digitsOnly = raw.replaceAll(RegExp(r'\D'), '');

      // Long uninterrupted number strings are normally barcodes or IDs.
      if (digitsOnly.length >= 7) continue;

      // In "Buy 2 for 100", the 2 is the offer quantity, not a price.
      if (bundleQuantityStart != null &&
          match.start == bundleQuantityStart &&
          match.end == bundleQuantityEnd) {
        continue;
      }

      final priceMinor = _parseAmount(raw);
      if (priceMinor == null || priceMinor < 0) continue;

      final left = math.max(0, match.start - 16).toInt();
      final right = math.min(text.length, match.end + 18).toInt();
      final nearby = text.substring(left, right);
      final prefix = text.substring(left, match.start);
      final suffix = text.substring(match.end, right);
      final isMeasureQuantity =
          RegExp(
            r'^\s*(?:g|kg|ml|l)\b',
            caseSensitive: false,
          ).hasMatch(suffix) &&
          RegExp(r'(?:/|\bper)\s*$', caseSensitive: false).hasMatch(prefix);
      if (isMeasureQuantity) continue;

      final hasCurrency = _hasCurrencyMarker(prefix, suffix);
      final hasTwoDecimals = _hasTwoDecimalPlaces(raw);
      final isUnitPrice =
          _unitPattern.hasMatch(nearby) ||
          (surroundingText != null && _unitPattern.hasMatch(surroundingText));
      final isPercentOrOff =
          RegExp(
            r'^\s*(?:%|off\b|discount\b)',
            caseSensitive: false,
          ).hasMatch(suffix) ||
          RegExp(
            r'\b(?:off|discount)\s*$',
            caseSensitive: false,
          ).hasMatch(prefix);
      final isPromoAmount = !hasCurrency && _promoWordPattern.hasMatch(nearby);
      final isBundlePrice =
          bundlePriceStart != null &&
          match.start == bundlePriceStart &&
          match.end == bundlePriceEnd;
      final isSmallText = boundingBoxHeight > 0 && boundingBoxHeight < 14;

      final warnings = <String>[];
      var score = 10;

      if (hasCurrency) score += 35;
      if (hasTwoDecimals) score += 24;
      if (boundingBoxHeight > 0) {
        score += (math.min(boundingBoxHeight, 72) / 2.4).round();
      }
      if (isUnitPrice) {
        warnings.add('Unit price');
        score -= 48;
      }
      if (isPercentOrOff || isPromoAmount) {
        warnings.add('Promotion');
        score -= 42;
      }
      if (isBundlePrice) {
        warnings.add('Multi-buy offer');
        score -= 12;
      }
      if (isSmallText) {
        warnings.add('Small text');
        score -= 20;
      }

      output.add(
        PriceCandidate(
          rawText: raw,
          priceMinor: priceMinor,
          boundingBoxHeight: boundingBoxHeight,
          rankScore: score,
          warnings: List.unmodifiable(warnings),
        ),
      );
    }

    output.sort((a, b) {
      final scoreOrder = b.rankScore.compareTo(a.rankScore);
      if (scoreOrder != 0) return scoreOrder;
      final sizeOrder = b.boundingBoxHeight.compareTo(a.boundingBoxHeight);
      if (sizeOrder != 0) return sizeOrder;
      return a.rawText.compareTo(b.rawText);
    });

    return List.unmodifiable(output);
  }

  static int? _parseAmount(String raw) {
    try {
      return Money.parseToMinorUnits(raw);
    } on FormatException {
      return null;
    } on RangeError {
      return null;
    }
  }

  static bool _hasCurrencyMarker(String prefix, String suffix) {
    final before = RegExp(
      r'(?:(?:₱|\$|€|£|¥|₹)\s*|\b(?:PHP|USD|EUR|GBP|CAD|AUD|SGD|HKD|JPY|CNY|RMB|P)\s*)$',
      caseSensitive: false,
    );
    final after = RegExp(
      r'^\s*(?:PHP|USD|EUR|GBP|CAD|AUD|SGD|HKD|JPY|CNY|RMB|P)\b',
      caseSensitive: false,
    );
    return before.hasMatch(prefix) || after.hasMatch(suffix);
  }

  static bool _hasTwoDecimalPlaces(String raw) {
    final separator = math
        .max(raw.lastIndexOf('.'), raw.lastIndexOf(','))
        .toInt();
    if (separator < 0) return false;
    final fraction = raw.substring(separator + 1);
    return fraction.length == 2 && RegExp(r'^\d{2}$').hasMatch(fraction);
  }
}
