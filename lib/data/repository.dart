import 'database.dart';
import '../domain/trip_archive.dart';
import '../domain/price_insight.dart';

/// Keeps UI widgets independent from Drift query details.
class CartBuddyRepository {
  const CartBuddyRepository(this.database);

  final AppDatabase database;

  Stream<Trip?> watchActiveTrip() => database.watchActiveTrip();
  Stream<List<Trip>> watchFinishedTrips() => database.watchFinishedTrips();
  Stream<AppSetting> watchSettings() => database.watchSettings();
  Stream<List<Category>> watchCategories() => database.watchCategories();
  Stream<List<Item>> watchItems(int tripId) => database.watchItems(tripId);
  Future<List<PriceMemory>> searchPriceMemories(String query) =>
      database.searchPriceMemories(query);
  Stream<List<PriceInsight>> watchPriceInsights() =>
      database.watchPriceInsights();
  Future<List<PriceHistory>> getPriceHistory(String productName) =>
      database.getPriceHistory(productName);

  Future<int> createTrip({required String name, int budgetMinor = 0}) =>
      database.createTrip(name: name, budgetMinor: budgetMinor);

  Future<int> startNewTrip({
    required String name,
    required int budgetMinor,
    int? discardActiveTripId,
  }) => database.startNewTrip(
    name: name,
    budgetMinor: budgetMinor,
    discardActiveTripId: discardActiveTripId,
  );

  Future<void> updateBudget(int tripId, int budgetMinor) =>
      database.updateTripBudget(tripId, budgetMinor);

  Future<void> updateCurrencySymbol(String symbol) =>
      database.updateCurrencySymbol(symbol);
  Future<void> updateThemeMode(String mode) => database.updateThemeMode(mode);

  Future<void> finishTrip(int tripId) => database.finishTrip(tripId);

  Future<TripArchive> exportFinishedTrip(
    int tripId, {
    required String currencySymbol,
  }) => database.exportFinishedTrip(tripId, currencySymbol: currencySymbol);

  Future<bool> hasMatchingFinishedTrip(TripArchive archive) =>
      database.hasMatchingFinishedTrip(archive);

  Future<int> importFinishedTrip(TripArchive archive) =>
      database.importFinishedTrip(archive);

  Future<void> deleteFinishedTrip(int tripId) =>
      database.deleteFinishedTrip(tripId);

  Future<int> reuseTripList({
    required int sourceTripId,
    required String name,
    required int budgetMinor,
    int? discardActiveTripId,
  }) => database.reuseTripList(
    sourceTripId: sourceTripId,
    name: name,
    budgetMinor: budgetMinor,
    discardActiveTripId: discardActiveTripId,
  );

  Future<void> clearAllTripData() => database.clearAllTripData();

  Future<int> addScannedItemToCart({
    required int tripId,
    required String name,
    required int categoryId,
    required int quantity,
    required int actualPriceMinor,
  }) => database.addScannedItemToCart(
    tripId: tripId,
    name: name,
    categoryId: categoryId,
    quantity: quantity,
    actualPriceMinor: actualPriceMinor,
  );

  Future<int> addItem({
    required int tripId,
    required String name,
    required int categoryId,
    required int quantity,
    required int? plannedPrice,
  }) {
    return database.addItem(
      tripId: tripId,
      name: name,
      categoryId: categoryId,
      quantity: quantity,
      plannedPrice: plannedPrice,
    );
  }

  Future<void> updateItem({
    required int id,
    required String name,
    required int categoryId,
    required int quantity,
    required int? plannedPrice,
    required int? actualPrice,
  }) {
    return database.updateItem(
      id: id,
      name: name,
      categoryId: categoryId,
      quantity: quantity,
      plannedPrice: plannedPrice,
      actualPrice: actualPrice,
    );
  }

  Future<void> updateQuantity(int itemId, int quantity) =>
      database.updateItemQuantity(itemId, quantity);

  Future<void> moveToCart(int itemId, int actualPriceMinor) =>
      database.moveItemToCart(itemId, actualPriceMinor);

  Future<void> deleteItem(int itemId) => database.deleteItem(itemId);
  Future<void> deleteItems(List<int> itemIds) => database.deleteItems(itemIds);

  Future<int> addCategory(String name) => database.addCategory(name: name);
  Future<void> renameCategory(int categoryId, String name) =>
      database.renameCategory(categoryId, name);
  Future<void> deleteCategory(int categoryId) =>
      database.deleteCategory(categoryId);
  Future<void> reorderCategories(List<int> orderedIds) =>
      database.reorderCategories(orderedIds);
}
