/// Converts product names into stable keys for local price-memory matching.
///
/// Punctuation and repeated whitespace are ignored, so names such as
/// "Whole-Milk" and "whole milk" share the same saved price.
String normalizePriceMemoryName(String name) {
  return name
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');
}

/// Makes a readable suggestion label from the normalized lookup key.
String displayPriceMemoryName(String normalizedName) {
  return normalizedName
      .split(' ')
      .where((word) => word.isNotEmpty)
      .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
      .join(' ');
}
