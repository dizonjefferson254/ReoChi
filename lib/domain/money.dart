/// Money helpers for Cart Buddy.
///
/// All persisted amounts are integer minor units (centavos for PHP). No money
/// calculation in this file uses floating point arithmetic.
class Money {
  Money._();

  /// Highest integer SQLite can safely persist as a signed 64-bit INTEGER.
  static const int maxMinorUnits = 9223372036854775807;

  /// Parses a user-entered amount into minor units.
  ///
  /// Examples accepted: `100`, `₱1,234.50`, `PHP 1,234.50`, `1.234,50`,
  /// `1234,5`, `$25.00`, and `P 250`.
  ///
  /// When both separators appear, the last separator is treated as the
  /// decimal separator. When only one separator appears with exactly three
  /// trailing digits, it is treated as a thousands separator.
  static int parseToMinorUnits(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Enter an amount.');
    }
    if (trimmed.contains('-')) {
      throw const FormatException('Negative prices are not allowed.');
    }

    final numeric = trimmed.replaceAll(RegExp(r'[^0-9,.]'), '');
    if (numeric.isEmpty || !RegExp(r'[0-9]').hasMatch(numeric)) {
      throw const FormatException('Enter a valid amount.');
    }

    final lastDot = numeric.lastIndexOf('.');
    final lastComma = numeric.lastIndexOf(',');
    final hasDot = lastDot >= 0;
    final hasComma = lastComma >= 0;

    String wholeDigits;
    String fractionDigits = '';

    if (hasDot && hasComma) {
      final decimalIndex = lastDot > lastComma ? lastDot : lastComma;
      wholeDigits = numeric
          .substring(0, decimalIndex)
          .replaceAll(RegExp(r'[,.]'), '');
      fractionDigits = numeric
          .substring(decimalIndex + 1)
          .replaceAll(RegExp(r'[,.]'), '');
    } else if (hasDot || hasComma) {
      final separator = hasDot ? '.' : ',';
      final lastIndex = numeric.lastIndexOf(separator);
      final trailingDigits = numeric.length - lastIndex - 1;
      final separatorCount = separator.allMatches(numeric).length;

      if (trailingDigits == 3) {
        // A single three-digit group after the separator is conventionally
        // thousands grouping (e.g. 1,234). Multiple groups are grouped too.
        wholeDigits = numeric.replaceAll(separator, '');
      } else if (trailingDigits == 0) {
        throw const FormatException('Add digits after the decimal separator.');
      } else if (trailingDigits <= 2) {
        wholeDigits = numeric.substring(0, lastIndex).replaceAll(separator, '');
        fractionDigits = numeric.substring(lastIndex + 1);
      } else if (separatorCount > 1) {
        // For malformed grouping like 12,34,56, interpret the final group as
        // decimal digits and remove earlier grouping separators.
        wholeDigits = numeric.substring(0, lastIndex).replaceAll(separator, '');
        fractionDigits = numeric.substring(lastIndex + 1);
      } else {
        throw const FormatException('Use no more than two decimal places.');
      }
    } else {
      wholeDigits = numeric;
    }

    if (wholeDigits.isEmpty) wholeDigits = '0';
    if (fractionDigits.length > 2) {
      throw const FormatException('Use no more than two decimal places.');
    }
    if (fractionDigits.isNotEmpty &&
        !RegExp(r'^[0-9]+$').hasMatch(fractionDigits)) {
      throw const FormatException('Enter a valid amount.');
    }
    if (!RegExp(r'^[0-9]+$').hasMatch(wholeDigits)) {
      throw const FormatException('Enter a valid amount.');
    }

    final whole = int.tryParse(wholeDigits);
    if (whole == null || whole > maxMinorUnits ~/ 100) {
      throw const FormatException('That amount is too large.');
    }

    final paddedFraction = fractionDigits.padRight(2, '0');
    final fraction = paddedFraction.isEmpty ? 0 : int.parse(paddedFraction);
    final maxWhole = maxMinorUnits ~/ 100;
    final maxFraction = maxMinorUnits % 100;
    if (whole > maxWhole || (whole == maxWhole && fraction > maxFraction)) {
      throw const FormatException('That amount is too large.');
    }
    return whole * 100 + fraction;
  }

  /// Returns a decimal-only edit string such as `1234.50`.
  static String toEditableString(int amount) {
    final isNegative = amount < 0;
    final absolute = amount.abs();
    final whole = absolute ~/ 100;
    final fraction = (absolute % 100).toString().padLeft(2, '0');
    return "${isNegative ? '-' : ''}$whole.$fraction";
  }

  /// Formats integer minor units with grouping and exactly two decimals.
  static String formatMinorUnits(int amount, {String symbol = '₱'}) {
    final isNegative = amount < 0;
    final absolute = amount.abs();
    final whole = absolute ~/ 100;
    final fraction = (absolute % 100).toString().padLeft(2, '0');
    final groupedWhole = _groupThousands(whole.toString());
    final sign = isNegative ? '-' : '';
    final symbolSeparator = symbol.length > 1 ? ' ' : '';
    return '$symbol$symbolSeparator$sign$groupedWhole.$fraction';
  }

  /// Multiplies a unit amount by a positive quantity without overflow.
  static int multiplyMinorUnits(int unitPrice, int quantity) {
    if (unitPrice < 0) {
      throw ArgumentError.value(
        unitPrice,
        'unitPrice',
        'Must not be negative.',
      );
    }
    if (quantity < 1) {
      throw ArgumentError.value(quantity, 'quantity', 'Must be at least 1.');
    }
    if (unitPrice != 0 && unitPrice > maxMinorUnits ~/ quantity) {
      throw RangeError('The line total is too large to store.');
    }
    return unitPrice * quantity;
  }

  /// Adds two non-negative money amounts without overflowing SQLite INTEGER.
  static int addMinorUnits(int first, int second) {
    if (first < 0 || second < 0) {
      throw ArgumentError('Money totals must be non-negative.');
    }
    if (second > maxMinorUnits - first) {
      throw RangeError('The total is too large to store.');
    }
    return first + second;
  }

  static String _groupThousands(String digits) {
    final buffer = StringBuffer();
    for (var index = 0; index < digits.length; index++) {
      if (index > 0 && (digits.length - index) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(digits[index]);
    }
    return buffer.toString();
  }
}
