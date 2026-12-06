import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:cart_buddy/domain/price_scan_region.dart';

void main() {
  group('PriceScanRegion', () {
    test('accepts price text centered inside the guide', () {
      expect(
        PriceScanRegion.contains(
          boundingBox: const Rect.fromLTWH(430, 570, 140, 60),
          imageSize: const Size(1000, 1000),
          rotationDegrees: 0,
          isAndroid: true,
        ),
        isTrue,
      );
    });

    test('rejects text outside the horizontal guide boundary', () {
      expect(
        PriceScanRegion.contains(
          boundingBox: const Rect.fromLTWH(40, 470, 80, 50),
          imageSize: const Size(1000, 1000),
          rotationDegrees: 0,
          isAndroid: true,
        ),
        isFalse,
      );
    });

    test('rejects text outside the vertical guide boundary', () {
      expect(
        PriceScanRegion.contains(
          boundingBox: const Rect.fromLTWH(450, 80, 100, 50),
          imageSize: const Size(1000, 1000),
          rotationDegrees: 0,
          isAndroid: true,
        ),
        isFalse,
      );
    });

    test('handles Android quarter-turn camera image dimensions', () {
      // The camera buffer is 1280x720; after a 90-degree ML Kit rotation,
      // its coordinate axes use the swapped dimensions for normalization.
      expect(
        PriceScanRegion.contains(
          boundingBox: const Rect.fromLTWH(330, 600, 60, 80),
          imageSize: const Size(1280, 720),
          rotationDegrees: 90,
          isAndroid: true,
        ),
        isTrue,
      );
    });

    test('rejects invalid image dimensions', () {
      expect(
        PriceScanRegion.contains(
          boundingBox: const Rect.fromLTWH(10, 10, 20, 20),
          imageSize: Size.zero,
          rotationDegrees: 0,
          isAndroid: true,
        ),
        isFalse,
      );
    });
  });
}
