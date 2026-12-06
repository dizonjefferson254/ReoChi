import 'dart:convert';

import 'package:cart_buddy/domain/trip_archive.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final createdAt = DateTime.utc(2026, 12, 1, 9);
  final finishedAt = DateTime.utc(2026, 12, 1, 10);

  TripArchive createArchive({
    int plannedPriceMinor = 8950,
    int actualPriceMinor = 9245,
    int quantity = 2,
    String categoryName = 'Foods',
  }) {
    return TripArchive(
      tripName: 'Weekly groceries',
      budgetMinor: 300000,
      createdAt: createdAt,
      finishedAt: finishedAt,
      currencySymbol: '₱',
      exportedAt: DateTime.utc(2026, 12, 1, 10, 1),
      categories: [
        TripArchiveCategory(
          name: categoryName,
          icon: '🥬',
          sortOrder: 0,
          isDefault: true,
        ),
      ],
      items: [
        TripArchiveItem(
          name: 'Milk',
          categoryName: categoryName,
          quantity: quantity,
          plannedPriceMinor: plannedPriceMinor,
          actualPriceMinor: actualPriceMinor,
          inCart: true,
          createdAt: createdAt,
        ),
      ],
    );
  }

  test('round trip preserves centavos, quantities, categories and dates', () {
    final decoded = TripArchive.decode(createArchive().encode());

    expect(decoded.tripName, 'Weekly groceries');
    expect(decoded.budgetMinor, 300000);
    expect(decoded.currencySymbol, '₱');
    expect(decoded.createdAt, createdAt);
    expect(decoded.finishedAt, finishedAt);
    expect(decoded.items.single.plannedPriceMinor, 8950);
    expect(decoded.items.single.actualPriceMinor, 9245);
    expect(decoded.items.single.quantity, 2);
    expect(decoded.items.single.categoryName, 'Foods');
    expect(decoded.items.single.inCart, isTrue);
  });

  test('rejects a file that is not a Cart Buddy archive', () {
    final json = createArchive().toJson()..['format'] = 'other_app';

    expect(
      () => TripArchive.decode(_encodeJson(json)),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects unsupported archive versions', () {
    final json = createArchive().toJson()..['version'] = 99;

    expect(
      () => TripArchive.decode(_encodeJson(json)),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects decimal JSON prices instead of silently rounding them', () {
    final json = createArchive().toJson();
    final items = json['items'] as List<Object?>;
    (items.single as Map<String, Object?>)['actualPriceMinor'] = 92.45;

    expect(
      () => TripArchive.decode(_encodeJson(json)),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects invalid quantity', () {
    final json = createArchive().toJson();
    final items = json['items'] as List<Object?>;
    (items.single as Map<String, Object?>)['quantity'] = 0;

    expect(
      () => TripArchive.decode(_encodeJson(json)),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects items whose category is missing from the archive', () {
    final json = createArchive().toJson();
    final items = json['items'] as List<Object?>;
    (items.single as Map<String, Object?>)['categoryName'] = 'Missing';

    expect(
      () => TripArchive.decode(_encodeJson(json)),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects a budget outside SQLite integer range', () {
    final json = createArchive().toJson();
    final encoded = _encodeJson(
      json,
    ).replaceAll('"budgetMinor":300000', '"budgetMinor":9223372036854775808');

    expect(() => TripArchive.decode(encoded), throwsA(isA<FormatException>()));
  });

  test('rejects a price outside SQLite integer range', () {
    final json = createArchive().toJson();
    final encoded = _encodeJson(json).replaceAll(
      '"actualPriceMinor":9245',
      '"actualPriceMinor":9223372036854775808',
    );

    expect(() => TripArchive.decode(encoded), throwsA(isA<FormatException>()));
  });

  test('readable text includes exact centavo totals', () {
    final text = createArchive().toReadableText();

    expect(text, contains('₱184.90'));
    expect(text, contains('₱89.50'));
    expect(text, contains('Milk × 2'));
  });

  test('rejects an item total that would overflow SQLite integer range', () {
    final json = createArchive(
      actualPriceMinor: maxSqliteInteger,
      quantity: 2,
    ).toJson();

    expect(
      () => TripArchive.decode(_encodeJson(json)),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects files larger than the supported limit', () {
    final oversized = ' ' * (maxTripArchiveBytes + 1);

    expect(
      () => TripArchive.decode(oversized),
      throwsA(isA<FormatException>()),
    );
  });
}

String _encodeJson(Map<String, Object?> json) => jsonEncode(json);
