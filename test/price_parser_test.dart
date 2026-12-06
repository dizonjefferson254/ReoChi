import 'package:flutter_test/flutter_test.dart';
import 'package:cart_buddy/domain/price_parser.dart';

void main() {
  group('PriceParser', () {
    test('recognizes peso sign and whole amount', () {
      final candidates = PriceParser.parse('₱100');
      expect(candidates, hasLength(1));
      expect(candidates.single.priceMinor, 10000);
    });

    test('recognizes PHP code and comma thousands with dot decimals', () {
      final candidates = PriceParser.parse('PHP 1,299.00');
      expect(candidates.single.priceMinor, 129900);
    });

    test('recognizes dollar currency', () {
      expect(PriceParser.parse(r'$12.99').single.priceMinor, 1299);
    });

    test('recognizes euro currency', () {
      expect(PriceParser.parse('€3.50').single.priceMinor, 350);
    });

    test('recognizes P currency code', () {
      expect(PriceParser.parse('P 250').single.priceMinor, 25000);
    });

    test('recognizes a currency code after the number', () {
      expect(PriceParser.parse('50.00 PHP').single.priceMinor, 5000);
    });

    test('recognizes an international currency code before the amount', () {
      final candidate = PriceParser.parse('USD 1,234.50').single;
      expect(candidate.priceMinor, 123450);
      expect(
        candidate.rankScore,
        greaterThan(PriceParser.parse('1,234.50').single.rankScore),
      );
    });

    test('recognizes an international currency code after the amount', () {
      expect(PriceParser.parse('75.00 SGD').single.priceMinor, 7500);
    });

    test('recognizes common currency symbols', () {
      expect(PriceParser.parse('¥120').single.priceMinor, 12000);
      expect(PriceParser.parse('₹49.50').single.priceMinor, 4950);
    });

    test('recognizes a cents-only OCR token with a leading decimal point', () {
      final candidate = PriceParser.parse('.45').single;
      expect(candidate.rawText, '.45');
      expect(candidate.priceMinor, 45);
    });

    test('recognizes cents-only tokens with a currency marker and spacing', () {
      expect(PriceParser.parse('₱.45').single.priceMinor, 45);
      expect(PriceParser.parse('₱ .45').single.priceMinor, 45);
      expect(PriceParser.parse(',05').single.priceMinor, 5);
      expect(PriceParser.parse('0.45').single.priceMinor, 45);
    });

    test('recognizes comma decimals', () {
      expect(PriceParser.parse('15,99').single.priceMinor, 1599);
    });

    test('recognizes dot decimals', () {
      expect(PriceParser.parse('1234.50').single.priceMinor, 123450);
    });

    test('recognizes European grouped amount', () {
      expect(PriceParser.parse('1.234,50').single.priceMinor, 123450);
    });

    test('recognizes comma thousands without decimals', () {
      expect(PriceParser.parse('1,299').single.priceMinor, 129900);
    });

    test('recognizes dot thousands without decimals', () {
      expect(PriceParser.parse('1.299').single.priceMinor, 129900);
    });

    test('extracts both crossed-out old and new price values', () {
      final candidates = PriceParser.parse('OLD ₱199.00  NOW ₱149.00');
      expect(
        candidates.map((item) => item.priceMinor),
        containsAll([19900, 14900]),
      );
    });

    test('extracts two prices displayed side by side', () {
      final candidates = PriceParser.parse('₱199.00  ₱149.00');
      expect(candidates, hasLength(2));
    });

    test('flags price per kilogram', () {
      final candidate = PriceParser.parse('₱89.00 /kg').single;
      expect(candidate.priceMinor, 8900);
      expect(candidate.warnings, contains('Unit price'));
    });

    test('flags price per 100 grams', () {
      final candidate = PriceParser.parse('₱45 per 100g').single;
      expect(candidate.warnings, contains('Unit price'));
    });

    test('flags price per piece', () {
      final candidate = PriceParser.parse('₱12.50/pc').single;
      expect(candidate.warnings, contains('Unit price'));
    });

    test('flags percent-off number but keeps actual tagged price', () {
      final candidates = PriceParser.parse('10% OFF ₱90.00');
      final discount = candidates.singleWhere(
        (item) => item.priceMinor == 1000,
      );
      final shelfPrice = candidates.singleWhere(
        (item) => item.priceMinor == 9000,
      );
      expect(discount.warnings, contains('Promotion'));
      expect(shelfPrice.warnings, isEmpty);
    });

    test('recognizes buy-two-for bundle price and ignores quantity', () {
      final candidates = PriceParser.parse('Buy 2 for 100');
      expect(candidates, hasLength(1));
      expect(candidates.single.priceMinor, 10000);
      expect(candidates.single.warnings, contains('Multi-buy offer'));
    });

    test('ignores long barcode digits', () {
      expect(PriceParser.parse('4901234567894'), isEmpty);
    });

    test('keeps a normal price beside a barcode', () {
      final candidates = PriceParser.parse('Barcode 4901234567894  ₱99.00');
      expect(candidates, hasLength(1));
      expect(candidates.single.priceMinor, 9900);
    });

    test('flags small OCR text', () {
      final candidate = PriceParser.parse(
        '₱12.00',
        boundingBoxHeight: 10,
      ).single;
      expect(candidate.warnings, contains('Small text'));
    });

    test(
      'ranks larger text above smaller text when signals otherwise match',
      () {
        final small = PriceParser.parse('₱99.00', boundingBoxHeight: 12).single;
        final large = PriceParser.parse('₱99.00', boundingBoxHeight: 48).single;
        expect(large.rankScore, greaterThan(small.rankScore));
      },
    );

    test('two decimal places raise rank', () {
      final noDecimals = PriceParser.parse(
        '₱100',
        boundingBoxHeight: 24,
      ).single;
      final twoDecimals = PriceParser.parse(
        '₱100.00',
        boundingBoxHeight: 24,
      ).single;
      expect(twoDecimals.rankScore, greaterThan(noDecimals.rankScore));
    });

    test('currency marker raises rank', () {
      final bare = PriceParser.parse('100.00', boundingBoxHeight: 24).single;
      final marked = PriceParser.parse('₱100.00', boundingBoxHeight: 24).single;
      expect(marked.rankScore, greaterThan(bare.rankScore));
    });

    test('returns no candidates for empty or text-only input', () {
      expect(PriceParser.parse(''), isEmpty);
      expect(PriceParser.parse('SPECIAL PRICE TODAY'), isEmpty);
    });

    test('rejects malformed long decimal values', () {
      expect(PriceParser.parse('₱1.2345'), isEmpty);
    });

    test('flags a save amount as promotional when not currency-marked', () {
      final candidates = PriceParser.parse('SAVE 50 TODAY');
      expect(candidates.single.warnings, contains('Promotion'));
    });

    test('flags an amount when the word off appears before it', () {
      final candidate = PriceParser.parse('OFF 20').single;
      expect(candidate.warnings, contains('Promotion'));
    });

    test('ranks currency price above promotional percentage', () {
      final candidates = PriceParser.parse('10% OFF ₱90.00');
      expect(candidates.first.priceMinor, 9000);
    });
  });
}
