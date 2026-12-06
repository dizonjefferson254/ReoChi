import 'package:flutter_test/flutter_test.dart';
import 'package:cart_buddy/domain/price_memory.dart';

void main() {
  group('price memory product names', () {
    test('normalizes case, punctuation, and repeated whitespace', () {
      expect(
        normalizePriceMemoryName('  Napkin (Triple Pack, Pink)  '),
        'napkin triple pack pink',
      );
      expect(normalizePriceMemoryName('Whole-Milk'), 'whole milk');
    });

    test('formats a readable suggestion label', () {
      expect(displayPriceMemoryName('ariel powder'), 'Ariel Powder');
    });

    test('returns an empty key for punctuation-only input', () {
      expect(normalizePriceMemoryName('--- !!!'), isEmpty);
    });
  });
}
