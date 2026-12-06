import 'dart:ui';

/// Central area of the camera image where a price tag should be aligned.
///
/// Coordinates are normalized after accounting for the Android quarter-turn
/// image-axis swap used by ML Kit. Keeping this logic pure makes the targeting
/// behavior testable without opening a native camera.
class PriceScanRegion {
  PriceScanRegion._();

  /// The central 76% of the image width and 40% of its height.
  static const Rect normalizedBounds = Rect.fromLTRB(0.12, 0.30, 0.88, 0.70);

  static bool contains({
    required Rect boundingBox,
    required Size imageSize,
    required int rotationDegrees,
    required bool isAndroid,
  }) {
    if (imageSize.width <= 0 || imageSize.height <= 0 || boundingBox.isEmpty) {
      return false;
    }

    final values = <double>[
      imageSize.width,
      imageSize.height,
      boundingBox.left,
      boundingBox.top,
      boundingBox.right,
      boundingBox.bottom,
    ];
    if (values.any((value) => !value.isFinite)) return false;

    // ML Kit's Android text bounds use the rotated image coordinate space.
    // For 90/270 degree rotations, the coordinate axes use swapped dimensions.
    final isQuarterTurn = isAndroid && rotationDegrees % 180 != 0;
    final coordinateWidth = isQuarterTurn ? imageSize.height : imageSize.width;
    final coordinateHeight = isQuarterTurn ? imageSize.width : imageSize.height;

    final center = Offset(
      boundingBox.center.dx / coordinateWidth,
      boundingBox.center.dy / coordinateHeight,
    );
    return normalizedBounds.contains(center);
  }
}
