import 'package:flutter_test/flutter_test.dart';
import 'package:cart_buddy/domain/money.dart';

void main() {
  group('Money.formatMinorUnits currency choices', () {
    test('formats a multi-letter currency code with a separating space', () {
      expect(Money.formatMinorUnits(123456, symbol: 'PHP'), 'PHP 1,234.56');
    });

    test('keeps symbol currencies directly beside the amount', () {
      expect(Money.formatMinorUnits(123456, symbol: '₱'), '₱1,234.56');
      expect(Money.formatMinorUnits(123456, symbol: r'$'), r'$1,234.56');
      expect(Money.formatMinorUnits(123456, symbol: '€'), '€1,234.56');
    });
  });
}
