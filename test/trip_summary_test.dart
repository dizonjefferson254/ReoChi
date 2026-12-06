import 'package:flutter_test/flutter_test.dart';

import 'package:cart_buddy/domain/trip_summary.dart';

void main() {
  group('calculateTripSummary', () {
    test('snapshots actual cart spending and all item quantities', () {
      final summary = calculateTripSummary([
        const TripSummaryLine(
          quantity: 2,
          inCart: true,
          actualPriceMinor: 12550,
        ),
        const TripSummaryLine(
          quantity: 3,
          inCart: false,
          actualPriceMinor: null,
        ),
        const TripSummaryLine(
          quantity: 1,
          inCart: true,
          actualPriceMinor: 8999,
        ),
      ]);

      expect(summary.spentMinor, 12550 * 2 + 8999);
      expect(summary.totalQuantity, 6);
      expect(summary.cartQuantity, 3);
      expect(summary.productLines, 3);
      expect(summary.cartProductLines, 2);
    });

    test('ignores planned items when calculating actual spending', () {
      final summary = calculateTripSummary([
        const TripSummaryLine(
          quantity: 4,
          inCart: false,
          actualPriceMinor: 5000,
        ),
      ]);

      expect(summary.spentMinor, 0);
      expect(summary.totalQuantity, 4);
      expect(summary.cartQuantity, 0);
    });

    test('treats a cart line without an actual price as zero spending', () {
      final summary = calculateTripSummary([
        const TripSummaryLine(quantity: 2, inCart: true),
      ]);

      expect(summary.spentMinor, 0);
      expect(summary.cartQuantity, 2);
    });

    test('returns zero values for an empty trip', () {
      final summary = calculateTripSummary(const []);

      expect(summary.spentMinor, 0);
      expect(summary.totalQuantity, 0);
      expect(summary.cartQuantity, 0);
      expect(summary.productLines, 0);
      expect(summary.cartProductLines, 0);
    });

    test('rejects invalid quantities', () {
      expect(
        () => calculateTripSummary([
          const TripSummaryLine(
            quantity: 0,
            inCart: true,
            actualPriceMinor: 100,
          ),
        ]),
        throwsArgumentError,
      );
    });

    test('rejects a total that overflows a SQLite integer', () {
      expect(
        () => calculateTripSummary([
          const TripSummaryLine(
            quantity: 9999,
            inCart: true,
            actualPriceMinor: 9223372036854775807,
          ),
        ]),
        throwsRangeError,
      );
    });
  });
}
