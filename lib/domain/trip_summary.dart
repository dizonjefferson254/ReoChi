import 'money.dart';

/// The fields needed to take a stable trip-finish snapshot.
class TripSummaryLine {
  const TripSummaryLine({
    required this.quantity,
    required this.inCart,
    this.actualPriceMinor,
  });

  final int quantity;
  final bool inCart;
  final int? actualPriceMinor;
}

class TripSummary {
  const TripSummary({
    required this.spentMinor,
    required this.totalQuantity,
    required this.cartQuantity,
    required this.productLines,
    required this.cartProductLines,
  });

  final int spentMinor;
  final int totalQuantity;
  final int cartQuantity;
  final int productLines;
  final int cartProductLines;
}

TripSummary calculateTripSummary(Iterable<TripSummaryLine> lines) {
  var spent = 0;
  var totalQuantity = 0;
  var cartQuantity = 0;
  var productLines = 0;
  var cartProductLines = 0;

  for (final line in lines) {
    if (line.quantity < 1 || line.quantity > 9999) {
      throw ArgumentError.value(line.quantity, 'quantity');
    }
    productLines++;
    totalQuantity += line.quantity;
    if (line.inCart) {
      cartProductLines++;
      cartQuantity += line.quantity;
      final price = line.actualPriceMinor;
      if (price != null) {
        spent = Money.addMinorUnits(
          spent,
          Money.multiplyMinorUnits(price, line.quantity),
        );
      }
    }
  }

  return TripSummary(
    spentMinor: spent,
    totalQuantity: totalQuantity,
    cartQuantity: cartQuantity,
    productLines: productLines,
    cartProductLines: cartProductLines,
  );
}
