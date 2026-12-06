import 'package:flutter_test/flutter_test.dart';
import 'package:cart_buddy/domain/money.dart';

void main() {
  group('Money.parseToMinorUnits', () {
    test('parses whole amounts', () {
      expect(Money.parseToMinorUnits('100'), 10000);
      expect(Money.parseToMinorUnits('P 250'), 25000);
      expect(Money.parseToMinorUnits('₱0'), 0);
    });

    test('parses currency symbols and codes', () {
      expect(Money.parseToMinorUnits('₱1,234.50'), 123450);
      expect(Money.parseToMinorUnits('PHP 1,234.50'), 123450);
      expect(Money.parseToMinorUnits(r'$25.00'), 2500);
    });

    test('parses cents-only decimal amounts as minor units', () {
      expect(Money.parseToMinorUnits('.45'), 45);
      expect(Money.parseToMinorUnits('0.45'), 45);
      expect(Money.parseToMinorUnits('.05'), 5);
      expect(Money.parseToMinorUnits(',45'), 45);
    });

    test('parses comma and dot decimal conventions', () {
      expect(Money.parseToMinorUnits('1.234,50'), 123450);
      expect(Money.parseToMinorUnits('1234,5'), 123450);
      expect(Money.parseToMinorUnits('1234.5'), 123450);
      expect(Money.parseToMinorUnits('99,99'), 9999);
    });

    test('treats a three-digit trailing group as thousands', () {
      expect(Money.parseToMinorUnits('1,234'), 123400);
      expect(Money.parseToMinorUnits('12,345'), 1234500);
      expect(Money.parseToMinorUnits('1.234'), 123400);
      expect(Money.parseToMinorUnits('1,234,567'), 123456700);
    });

    test('formats grouped amounts with two decimals', () {
      expect(Money.formatMinorUnits(123456), '₱1,234.56');
      expect(Money.formatMinorUnits(0), '₱0.00');
      expect(Money.formatMinorUnits(-1250), '₱-12.50');
    });

    test('rejects empty, negative, and invalid input', () {
      expect(() => Money.parseToMinorUnits(''), throwsFormatException);
      expect(() => Money.parseToMinorUnits('   '), throwsFormatException);
      expect(() => Money.parseToMinorUnits('-10'), throwsFormatException);
      expect(() => Money.parseToMinorUnits('free'), throwsFormatException);
      expect(Money.parseToMinorUnits('10.999'), 1099900);
      expect(() => Money.parseToMinorUnits('10.9999'), throwsFormatException);
    });
  });

  group('Money arithmetic', () {
    test('multiplies unit price by quantity in integer minor units', () {
      expect(Money.multiplyMinorUnits(1299, 3), 3897);
    });

    test('rejects zero or negative quantity', () {
      expect(() => Money.multiplyMinorUnits(100, 0), throwsArgumentError);
      expect(() => Money.multiplyMinorUnits(100, -1), throwsArgumentError);
    });

    test('guards against line total overflow', () {
      expect(
        () => Money.multiplyMinorUnits(Money.maxMinorUnits, 2),
        throwsRangeError,
      );
    });
  });
}
