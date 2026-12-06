import 'dart:convert';

import 'money.dart';
import 'budget_calculator.dart';
import 'trip_summary.dart';

const String tripArchiveFormat = 'cart_buddy_trip';
const int tripArchiveVersion = 1;
const int maxTripArchiveBytes = 5 * 1024 * 1024;
const int maxTripArchiveItems = 5000;
const int maxTripArchiveCategories = 200;
const int maxSqliteInteger = 9223372036854775807;

/// Portable, versioned representation of one completed Cart Buddy trip.
/// All monetary amounts are integer minor units (centavos/cents), never doubles.
class TripArchive {
  const TripArchive({
    required this.tripName,
    required this.budgetMinor,
    required this.createdAt,
    required this.finishedAt,
    required this.currencySymbol,
    required this.categories,
    required this.items,
    required this.exportedAt,
  });

  final String tripName;
  final int budgetMinor;
  final DateTime createdAt;
  final DateTime finishedAt;
  final String currencySymbol;
  final List<TripArchiveCategory> categories;
  final List<TripArchiveItem> items;
  final DateTime exportedAt;

  String encode() {
    final json = const JsonEncoder.withIndent('  ').convert(toJson());
    if (utf8.encode(json).length > maxTripArchiveBytes) {
      throw const FormatException('This trip export is larger than 5 MB.');
    }
    return json;
  }

  /// Human-readable companion text for messages and note apps. The JSON
  /// attachment remains the canonical lossless/importable representation.
  String toReadableText() {
    final summary = calculateTripSummary(
      items.map(
        (item) => TripSummaryLine(
          quantity: item.quantity,
          inCart: item.inCart,
          actualPriceMinor: item.actualPriceMinor,
        ),
      ),
    );
    final buffer = StringBuffer()
      ..writeln('CART BUDDY — $tripName')
      ..writeln('Finished: ${finishedAt.toLocal()}')
      ..writeln(
        'Budget: ${Money.formatMinorUnits(budgetMinor, symbol: currencySymbol)}',
      )
      ..writeln(
        'Actual spent: ${Money.formatMinorUnits(summary.spentMinor, symbol: currencySymbol)}',
      )
      ..writeln(
        'Items: ${summary.totalQuantity} · Purchased: ${summary.cartQuantity}',
      )
      ..writeln()
      ..writeln('SHOPPING ITEMS');

    if (items.isEmpty) {
      buffer.writeln('No items in this trip.');
    } else {
      for (final item in items) {
        final unitPrice = item.inCart
            ? item.actualPriceMinor
            : item.plannedPriceMinor;
        final lineAmount = unitPrice == null
            ? 'Not priced'
            : Money.formatMinorUnits(
                Money.multiplyMinorUnits(unitPrice, item.quantity),
                symbol: currencySymbol,
              );
        final priceDetails = <String>[];
        if (item.plannedPriceMinor != null) {
          priceDetails.add(
            'Estimate/unit ${Money.formatMinorUnits(item.plannedPriceMinor!, symbol: currencySymbol)}',
          );
        }
        if (item.actualPriceMinor != null) {
          priceDetails.add(
            'Actual/unit ${Money.formatMinorUnits(item.actualPriceMinor!, symbol: currencySymbol)}',
          );
        }
        if (priceDetails.isEmpty) priceDetails.add('No saved price');
        buffer.writeln(
          '${item.name} × ${item.quantity} — ${item.categoryName} — ${priceDetails.join(' · ')} — Line total: $lineAmount',
        );
      }
    }

    buffer
      ..writeln()
      ..writeln('Exported from Cart Buddy');
    return buffer.toString();
  }

  Map<String, Object?> toJson() => {
    'format': tripArchiveFormat,
    'version': tripArchiveVersion,
    'exportedAt': exportedAt.toUtc().toIso8601String(),
    'currencySymbol': currencySymbol,
    'trip': {
      'name': tripName,
      'budgetMinor': budgetMinor,
      'createdAt': createdAt.toIso8601String(),
      'finishedAt': finishedAt.toIso8601String(),
    },
    'categories': categories.map((category) => category.toJson()).toList(),
    'items': items.map((item) => item.toJson()).toList(),
  };

  factory TripArchive.decode(String source) {
    if (utf8.encode(source).length > maxTripArchiveBytes) {
      throw const FormatException('The selected file is larger than 5 MB.');
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      throw const FormatException('The selected file is not valid JSON.');
    }
    final root = _readMap(decoded, 'archive');

    if (_readString(root['format'], 'format') != tripArchiveFormat) {
      throw const FormatException('This is not a Cart Buddy trip file.');
    }
    final version = _readInt(root['version'], 'version', min: 1);
    if (version != tripArchiveVersion) {
      throw FormatException(
        'This trip file uses version $version, which this Cart Buddy version does not support.',
      );
    }

    final trip = _readMap(root['trip'], 'trip');
    final tripName = _readString(trip['name'], 'trip.name', maxLength: 80);
    final budgetMinor = _readInt(
      trip['budgetMinor'],
      'trip.budgetMinor',
      max: maxSqliteInteger,
    );
    final createdAt = _readDateTime(trip['createdAt'], 'trip.createdAt');
    final finishedAt = _readDateTime(trip['finishedAt'], 'trip.finishedAt');
    if (finishedAt.isBefore(createdAt)) {
      throw const FormatException(
        'The trip finish date is before its start date.',
      );
    }
    final exportedAt = _readDateTime(root['exportedAt'], 'exportedAt');
    final currencySymbol = _readString(
      root['currencySymbol'],
      'currencySymbol',
      maxLength: 8,
    );
    if (currencySymbol.trim().isEmpty ||
        currencySymbol.contains(RegExp(r'\s'))) {
      throw const FormatException(
        'The archive has an invalid currency symbol.',
      );
    }

    final rawCategories = root['categories'];
    if (rawCategories is! List ||
        rawCategories.length > maxTripArchiveCategories) {
      throw const FormatException('The archive has an invalid category list.');
    }
    final categories = rawCategories
        .map((value) => TripArchiveCategory.fromJson(value))
        .toList(growable: false);
    final categoryNames = <String>{};
    for (final category in categories) {
      if (!categoryNames.add(category.name.toLowerCase())) {
        throw FormatException(
          'The archive contains duplicate category "${category.name}".',
        );
      }
    }

    final rawItems = root['items'];
    if (rawItems is! List || rawItems.length > maxTripArchiveItems) {
      throw const FormatException('The archive has an invalid item list.');
    }
    final items = rawItems
        .map((value) => TripArchiveItem.fromJson(value))
        .toList(growable: false);
    for (final item in items) {
      if (!categoryNames.contains(item.categoryName.toLowerCase())) {
        throw FormatException(
          'Item "${item.name}" refers to missing category "${item.categoryName}".',
        );
      }
    }

    // Validate that both planned and actual line totals remain safe, even
    // when one of the prices is not currently used by the trip summary.
    try {
      for (final item in items) {
        if (item.plannedPriceMinor != null) {
          Money.multiplyMinorUnits(item.plannedPriceMinor!, item.quantity);
        }
        if (item.actualPriceMinor != null) {
          Money.multiplyMinorUnits(item.actualPriceMinor!, item.quantity);
        }
      }
      calculateBudget(
        budgetMinor: budgetMinor,
        lines: items.map(
          (item) => BudgetLine(
            quantity: item.quantity,
            inCart: item.inCart,
            actualPriceMinor: item.actualPriceMinor,
            plannedPriceMinor: item.plannedPriceMinor,
          ),
        ),
      );
      calculateTripSummary(
        items.map(
          (item) => TripSummaryLine(
            quantity: item.quantity,
            inCart: item.inCart,
            actualPriceMinor: item.actualPriceMinor,
          ),
        ),
      );
    } on Object catch (error) {
      throw FormatException(
        'The archive contains invalid or oversized totals: $error',
      );
    }

    return TripArchive(
      tripName: tripName,
      budgetMinor: budgetMinor,
      createdAt: createdAt,
      finishedAt: finishedAt,
      currencySymbol: currencySymbol,
      categories: List.unmodifiable(categories),
      items: List.unmodifiable(items),
      exportedAt: exportedAt,
    );
  }
}

class TripArchiveCategory {
  const TripArchiveCategory({
    required this.name,
    required this.icon,
    required this.sortOrder,
    required this.isDefault,
  });

  final String name;
  final String icon;
  final int sortOrder;
  final bool isDefault;

  Map<String, Object?> toJson() => {
    'name': name,
    'icon': icon,
    'sortOrder': sortOrder,
    'isDefault': isDefault,
  };

  factory TripArchiveCategory.fromJson(Object? value) {
    final map = _readMap(value, 'category');
    return TripArchiveCategory(
      name: _readString(map['name'], 'category.name', maxLength: 40),
      icon: _readString(map['icon'], 'category.icon', maxLength: 32),
      sortOrder: _readInt(map['sortOrder'], 'category.sortOrder', max: 100000),
      isDefault: _readBool(map['isDefault'], 'category.isDefault'),
    );
  }
}

class TripArchiveItem {
  const TripArchiveItem({
    required this.name,
    required this.categoryName,
    required this.quantity,
    required this.plannedPriceMinor,
    required this.actualPriceMinor,
    required this.inCart,
    required this.createdAt,
  });

  final String name;
  final String categoryName;
  final int quantity;
  final int? plannedPriceMinor;
  final int? actualPriceMinor;
  final bool inCart;
  final DateTime createdAt;

  Map<String, Object?> toJson() => {
    'name': name,
    'categoryName': categoryName,
    'quantity': quantity,
    'plannedPriceMinor': plannedPriceMinor,
    'actualPriceMinor': actualPriceMinor,
    'inCart': inCart,
    'createdAt': createdAt.toIso8601String(),
  };

  factory TripArchiveItem.fromJson(Object? value) {
    final map = _readMap(value, 'item');
    return TripArchiveItem(
      name: _readString(map['name'], 'item.name', maxLength: 100),
      categoryName: _readString(
        map['categoryName'],
        'item.categoryName',
        maxLength: 40,
      ),
      quantity: _readInt(map['quantity'], 'item.quantity', min: 1, max: 9999),
      plannedPriceMinor: _readNullableMoney(
        map['plannedPriceMinor'],
        'item.plannedPriceMinor',
      ),
      actualPriceMinor: _readNullableMoney(
        map['actualPriceMinor'],
        'item.actualPriceMinor',
      ),
      inCart: _readBool(map['inCart'], 'item.inCart'),
      createdAt: _readDateTime(map['createdAt'], 'item.createdAt'),
    );
  }
}

Map<String, Object?> _readMap(Object? value, String field) {
  if (value is! Map)
    throw FormatException('The $field field must be an object.');
  try {
    return Map<String, Object?>.from(value);
  } on Object {
    throw FormatException('The $field field contains invalid keys.');
  }
}

String _readString(Object? value, String field, {int? maxLength}) {
  if (value is! String) throw FormatException('The $field field must be text.');
  final clean = value.trim();
  if (clean.isEmpty || (maxLength != null && clean.length > maxLength)) {
    throw FormatException('The $field field is empty or too long.');
  }
  return clean;
}

int _readInt(Object? value, String field, {int min = 0, int? max}) {
  if (value is! int || value < min || (max != null && value > max)) {
    throw FormatException('The $field field must be a valid whole number.');
  }
  return value;
}

int? _readNullableMoney(Object? value, String field) {
  if (value == null) return null;
  return _readInt(value, field, max: maxSqliteInteger);
}

bool _readBool(Object? value, String field) {
  if (value is! bool)
    throw FormatException('The $field field must be true or false.');
  return value;
}

DateTime _readDateTime(Object? value, String field) {
  if (value is! String)
    throw FormatException('The $field field must be a date.');
  final date = DateTime.tryParse(value);
  if (date == null)
    throw FormatException('The $field field is not a valid date.');
  return date;
}
