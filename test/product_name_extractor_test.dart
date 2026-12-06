import 'package:flutter_test/flutter_test.dart';
import 'package:cart_buddy/domain/product_name_extractor.dart';

void main() {
  group('ProductNameExtractor', () {
    test('suggests a product name from a grocery label', () {
      expect(
        ProductNameExtractor.extract(const [
          ProductNameLine(text: 'Fresh Milk', height: 34),
          ProductNameLine(text: '₱ 89.50', height: 42),
        ]),
        'Fresh Milk',
      );
    });

    test('extracts a name when the price is printed on the same line', () {
      expect(
        ProductNameExtractor.extract(const [
          ProductNameLine(text: 'Fresh Milk ₱89.50', height: 36),
        ]),
        'Fresh Milk',
      );
    });

    test('prefers the larger product-name text', () {
      expect(
        ProductNameExtractor.extract(const [
          ProductNameLine(text: 'DAIRY FARM', height: 20),
          ProductNameLine(text: 'Whole Milk', height: 38),
        ]),
        'Whole Milk',
      );
    });

    test('ignores currency and price-only lines', () {
      expect(
        ProductNameExtractor.extract(const [
          ProductNameLine(text: '₱129.00', height: 40),
          ProductNameLine(text: 'PHP 1,299.00', height: 42),
        ]),
        isNull,
      );
    });

    test('ignores promotional and unit-price copy', () {
      expect(
        ProductNameExtractor.extract(const [
          ProductNameLine(text: 'SAVE 20% OFF', height: 40),
          ProductNameLine(text: '₱89/kg', height: 30),
          ProductNameLine(text: 'PER 100 G', height: 22),
        ]),
        isNull,
      );
    });

    test('ignores long barcode strings', () {
      expect(
        ProductNameExtractor.extract(const [
          ProductNameLine(text: '4901234567894', height: 42),
        ]),
        isNull,
      );
    });

    test('keeps a product name that contains a model or size number', () {
      expect(
        ProductNameExtractor.extract(const [
          ProductNameLine(text: 'Coca Cola 1.5L', height: 34),
        ]),
        'Coca Cola 1.5L',
      );
    });

    test('ignores generic shelf labels', () {
      expect(
        ProductNameExtractor.extract(const [
          ProductNameLine(text: 'REGULAR PRICE', height: 40),
          ProductNameLine(text: 'BEST BEFORE', height: 35),
        ]),
        isNull,
      );
    });
  });
}
