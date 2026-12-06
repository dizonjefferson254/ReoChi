import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cart_buddy/data/database.dart';

/// These fixtures model the database shapes expected by the existing
/// AppDatabase migrations. The repository does not currently contain archived
/// v1/v2 schema snapshots, so keep these fixtures explicit and update them
/// deliberately whenever migration history is recovered or changed.
AppDatabase _openLegacyDatabase({required int version}) {
  if (version < 1 || version > 3) {
    throw ArgumentError.value(
      version,
      'version',
      'Expected schema v1, v2 or v3.',
    );
  }

  return AppDatabase(
    NativeDatabase.memory(
      setup: (rawDb) {
        final tripSummaryColumns = version >= 2
            ? '''
              , finished_spent INTEGER NULL
              , finished_item_count INTEGER NULL
              , finished_cart_item_count INTEGER NULL
            '''
            : '';
        final starterListColumn = version >= 3
            ? ', starter_list_prepared INTEGER NOT NULL DEFAULT 0 '
                  'CHECK (starter_list_prepared IN (0, 1))'
            : '';

        rawDb.execute('''
          CREATE TABLE trips (
            id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL CHECK (length(name) BETWEEN 1 AND 80),
            budget INTEGER NOT NULL DEFAULT 0,
            status TEXT NOT NULL DEFAULT 'planning',
            created_at INTEGER NOT NULL,
            finished_at INTEGER NULL
            $tripSummaryColumns
            $starterListColumn
          );
        ''');

        rawDb.execute('''
          CREATE TABLE categories (
            id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL CHECK (length(name) BETWEEN 1 AND 40),
            icon TEXT NOT NULL DEFAULT '🛍️',
            sort_order INTEGER NOT NULL DEFAULT 0,
            is_default INTEGER NOT NULL DEFAULT 0
              CHECK (is_default IN (0, 1))
          );
        ''');

        rawDb.execute('''
          CREATE TABLE items (
            id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
            trip_id INTEGER NOT NULL
              REFERENCES trips (id) ON DELETE CASCADE,
            name TEXT NOT NULL CHECK (length(name) BETWEEN 1 AND 100),
            category_id INTEGER NOT NULL REFERENCES categories (id),
            quantity INTEGER NOT NULL DEFAULT 1,
            planned_price INTEGER NULL,
            actual_price INTEGER NULL,
            in_cart INTEGER NOT NULL DEFAULT 0 CHECK (in_cart IN (0, 1)),
            created_at INTEGER NOT NULL
          );
        ''');

        rawDb.execute('''
          CREATE TABLE price_memories (
            normalized_name TEXT NOT NULL PRIMARY KEY,
            last_price INTEGER NOT NULL,
            category_id INTEGER NULL
              REFERENCES categories (id) ON DELETE SET NULL
          );
        ''');

        if (version >= 2) {
          rawDb.execute('''
            CREATE TABLE app_settings (
              id INTEGER NOT NULL PRIMARY KEY,
              currency_symbol TEXT NOT NULL DEFAULT '₱',
              theme_mode TEXT NOT NULL DEFAULT 'system'
            );
          ''');
          rawDb.execute('''
            INSERT INTO app_settings (id, currency_symbol, theme_mode)
            VALUES (1, '€', 'dark');
          ''');
        }

        rawDb.execute('''
          INSERT INTO categories (id, name, icon, sort_order, is_default)
          VALUES (1, 'Foods', '🥬', 0, 1);
        ''');

        if (version == 1) {
          rawDb.execute('''
            INSERT INTO trips
              (id, name, budget, status, created_at, finished_at)
            VALUES
              (1, 'Legacy weekly shop', 250000, 'shopping', 1760000000, NULL);
          ''');
        } else {
          rawDb.execute('''
            INSERT INTO trips
              (id, name, budget, status, created_at, finished_at,
               finished_spent, finished_item_count, finished_cart_item_count)
            VALUES
              (1, 'Legacy completed shop', 300000, 'finished', 1760000000,
               1760003600, 14000, 2, 2);
          ''');
        }

        rawDb.execute('''
          INSERT INTO items
            (id, trip_id, name, category_id, quantity, planned_price,
             actual_price, in_cart, created_at)
          VALUES
            (1, 1, 'Rice', 1, 2, 6500, 7000, 1, 1760000100);
        ''');

        rawDb.execute('''
          INSERT INTO price_memories (normalized_name, last_price, category_id)
          VALUES ('rice', 7000, 1);
        ''');

        // Drift reads this value on open and runs AppDatabase.migration.
        rawDb.execute('PRAGMA user_version = $version;');
      },
    ),
  );
}

Future<int> _readSqliteSchemaVersion(AppDatabase database) async {
  final row = await database.customSelect('PRAGMA user_version').getSingle();
  return row.data['user_version'] as int;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppDatabase legacy migrations', () {
    late AppDatabase database;

    tearDown(() async {
      await database.close();
    });

    test('upgrades v1 to v4 without losing shopping data', () async {
      database = _openLegacyDatabase(version: 1);

      final trip = await database.select(database.trips).getSingle();
      final item = await database.select(database.items).getSingle();
      final memory = await database.select(database.priceMemories).getSingle();
      final category = await database.select(database.categories).getSingle();
      final settings = await database.select(database.appSettings).getSingle();

      expect(trip.id, 1);
      expect(trip.name, 'Legacy weekly shop');
      expect(trip.budget, 250000);
      expect(trip.status, 'shopping');
      expect(trip.finishedAt, isNull);
      expect(trip.finishedSpent, isNull);
      expect(trip.finishedItemCount, isNull);
      expect(trip.finishedCartItemCount, isNull);
      expect(trip.starterListPrepared, isFalse);

      expect(item.name, 'Rice');
      expect(item.quantity, 2);
      expect(item.plannedPrice, 6500);
      expect(item.actualPrice, 7000);
      expect(item.inCart, isTrue);

      expect(category.name, 'Foods');
      expect(memory.normalizedName, 'rice');
      expect(memory.lastPrice, 7000);
      expect(memory.categoryId, category.id);
      expect(await database.select(database.priceHistories).get(), isEmpty);

      // v1 had no settings table. The v1 -> v2 migration creates the row.
      expect(settings.id, 1);
      expect(settings.currencySymbol, '₱');
      expect(settings.themeMode, 'system');
      expect(await _readSqliteSchemaVersion(database), 4);

      final foreignKeyViolations = await database
          .customSelect('PRAGMA foreign_key_check')
          .get();
      expect(foreignKeyViolations, isEmpty);
    });

    test(
      'upgrades v2 to v4 while preserving preferences and trip summary',
      () async {
        database = _openLegacyDatabase(version: 2);

        final trip = await database.select(database.trips).getSingle();
        final settings = await database
            .select(database.appSettings)
            .getSingle();
        final item = await database.select(database.items).getSingle();

        expect(trip.id, 1);
        expect(trip.name, 'Legacy completed shop');
        expect(trip.status, 'finished');
        expect(trip.finishedSpent, 14000);
        expect(trip.finishedItemCount, 2);
        expect(trip.finishedCartItemCount, 2);
        expect(trip.starterListPrepared, isFalse);

        expect(item.name, 'Rice');
        expect(item.actualPrice, 7000);
        expect(settings.currencySymbol, '€');
        expect(settings.themeMode, 'dark');
        expect(await database.select(database.priceHistories).get(), isEmpty);
        expect(await _readSqliteSchemaVersion(database), 4);

        final foreignKeyViolations = await database
            .customSelect('PRAGMA foreign_key_check')
            .get();
        expect(foreignKeyViolations, isEmpty);
      },
    );

    test('upgrades v3 to v4 with an empty new price-history table', () async {
      database = _openLegacyDatabase(version: 3);

      final trip = await database.select(database.trips).getSingle();
      final item = await database.select(database.items).getSingle();
      final memory = await database.select(database.priceMemories).getSingle();

      expect(trip.name, 'Legacy completed shop');
      expect(trip.starterListPrepared, isFalse);
      expect(item.actualPrice, 7000);
      expect(memory.lastPrice, 7000);
      expect(await database.select(database.priceHistories).get(), isEmpty);
      expect(await _readSqliteSchemaVersion(database), 4);

      final foreignKeyViolations = await database
          .customSelect('PRAGMA foreign_key_check')
          .get();
      expect(foreignKeyViolations, isEmpty);
    });
  });
}
