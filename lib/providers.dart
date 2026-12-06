import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/database.dart';
import 'data/repository.dart';
import 'domain/price_insight.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  throw StateError('AppDatabase must be supplied by ProviderScope.');
});

final repositoryProvider = Provider<CartBuddyRepository>((ref) {
  return CartBuddyRepository(ref.watch(databaseProvider));
});

final activeTripProvider = StreamProvider<Trip?>((ref) {
  return ref.watch(repositoryProvider).watchActiveTrip();
});

final finishedTripsProvider = StreamProvider<List<Trip>>((ref) {
  return ref.watch(repositoryProvider).watchFinishedTrips();
});

final appSettingsProvider = StreamProvider<AppSetting>((ref) {
  return ref.watch(repositoryProvider).watchSettings();
});

final currencySymbolProvider = Provider<String>((ref) {
  return ref
      .watch(appSettingsProvider)
      .maybeWhen(
        data: (settings) => settings.currencySymbol,
        orElse: () => '₱',
      );
});

final categoriesProvider = StreamProvider<List<Category>>((ref) {
  return ref.watch(repositoryProvider).watchCategories();
});

final itemsProvider = StreamProvider.family<List<Item>, int>((ref, tripId) {
  return ref.watch(repositoryProvider).watchItems(tripId);
});

final priceInsightsProvider = StreamProvider<List<PriceInsight>>((ref) {
  return ref.watch(repositoryProvider).watchPriceInsights();
});

final priceHistoryProvider = FutureProvider.autoDispose
    .family<List<PriceHistory>, String>((ref, normalizedName) {
      return ref.watch(repositoryProvider).getPriceHistory(normalizedName);
    });
