import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import '../providers.dart';
import 'screens/cart_screen.dart';
import 'screens/history_screen.dart';
import 'screens/list_screen.dart';
import 'screens/price_insights_screen.dart';
import 'screens/price_scanner_screen.dart';
import 'screens/settings_screen.dart';
import 'widgets/category_management_sheet.dart';
import 'widgets/item_editor_sheet.dart';
import 'widgets/trip_setup_dialog.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final tripAsync = ref.watch(activeTripProvider);

    return tripAsync.when(
      data: (trip) {
        const titles = [
          'Shopping list',
          'Price scanner',
          'Your cart',
          'Price insights',
          'Trip history',
        ];
        final showingHistory = _selectedIndex == 4;
        final showingPriceInsights = _selectedIndex == 3;
        final title = titles[_selectedIndex];

        return Scaffold(
          appBar: AppBar(
            toolbarHeight: 78,
            titleSpacing: 16,
            backgroundColor: Theme.of(context).colorScheme.surface,
            surfaceTintColor: Colors.transparent,
            title: Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Theme.of(context).colorScheme.primary,
                        Theme.of(context).colorScheme.secondary,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const SizedBox(
                    width: 44,
                    height: 44,
                    child: Icon(
                      Icons.pets_rounded,
                      color: Colors.white,
                      size: 23,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'ReoChi',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.3,
                            ),
                      ),
                      Text(
                        trip == null ? title : '$title · ${trip.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              if (_selectedIndex == 0 && trip != null)
                IconButton(
                  tooltip: 'Manage categories',
                  onPressed: () => showCategoryManagementSheet(context),
                  icon: const Icon(Icons.category_outlined),
                ),
              IconButton(
                tooltip: 'Settings',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SettingsScreen(),
                  ),
                ),
                icon: const Icon(Icons.settings_outlined),
              ),
              if (trip != null && !showingHistory && !showingPriceInsights)
                PopupMenuButton<String>(
                  tooltip: 'Trip options',
                  onSelected: (value) {
                    if (value == 'finish') _finishCurrentTrip(context, trip);
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem<String>(
                      value: 'finish',
                      child: Row(
                        children: [
                          Icon(Icons.check_circle_outline),
                          SizedBox(width: 10),
                          Text('Finish trip'),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
          body: switch (_selectedIndex) {
            0 =>
              trip == null
                  ? _NoActiveTrip(onStart: () => _startNewTrip(context))
                  : ListScreen(
                      trip: trip,
                      onAddItem: () => _addItem(context, trip),
                    ),
            1 =>
              trip == null
                  ? _NoActiveTrip(onStart: () => _startNewTrip(context))
                  : PriceScannerScreen(trip: trip),
            2 =>
              trip == null
                  ? _NoActiveTrip(onStart: () => _startNewTrip(context))
                  : CartScreen(trip: trip),
            3 => const PriceInsightsScreen(),
            _ => TripHistoryScreen(
              onNewTrip: () => _startNewTrip(context, currentTrip: trip),
              onReuseTrip: (source) =>
                  _reuseTrip(context, source, currentTrip: trip),
            ),
          },
          floatingActionButton: _selectedIndex == 0 && trip != null
              ? FloatingActionButton.extended(
                  onPressed: () => _addItem(context, trip),
                  icon: const Icon(Icons.add),
                  label: const Text('Add item'),
                )
              : null,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) =>
                setState(() => _selectedIndex = index),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.list_alt_outlined),
                selectedIcon: Icon(Icons.list_alt),
                label: 'List',
              ),
              NavigationDestination(
                icon: Icon(Icons.document_scanner_outlined),
                selectedIcon: Icon(Icons.document_scanner),
                label: 'Scan',
              ),
              NavigationDestination(
                icon: Icon(Icons.shopping_cart_outlined),
                selectedIcon: Icon(Icons.shopping_cart),
                label: 'Cart',
              ),
              NavigationDestination(
                icon: Icon(Icons.insights_outlined),
                selectedIcon: Icon(Icons.insights),
                label: 'Prices',
              ),
              NavigationDestination(
                icon: Icon(Icons.history_outlined),
                selectedIcon: Icon(Icons.history),
                label: 'History',
              ),
            ],
          ),
        );
      },
      loading: () => const Scaffold(
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.pets_rounded, size: 44, color: Color(0xFF8B6BEA)),
                SizedBox(height: 12),
                Text('Opening ReoChi…'),
              ],
            ),
          ),
        ),
      ),
      error: (error, stack) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Text(
                'ReoChi could not open its local database.\n$error',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _addItem(BuildContext context, Trip trip) async {
    try {
      final categories = await ref.read(categoriesProvider.future);
      final settings = await ref.read(appSettingsProvider.future);
      final repository = ref.read(repositoryProvider);
      if (!context.mounted || categories.isEmpty) return;
      final result = await showItemEditorSheet(
        context,
        categories: categories,
        currencySymbol: settings.currencySymbol,
        searchPriceMemories: repository.searchPriceMemories,
      );
      if (result == null || !context.mounted) return;

      await repository.addItem(
        tripId: trip.id,
        name: result.name,
        categoryId: result.categoryId,
        quantity: result.quantity,
        plannedPrice: result.priceMinor,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${result.name} added to your list')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not add item: $error')));
      }
    }
  }

  Future<void> _finishCurrentTrip(BuildContext context, Trip trip) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Finish this trip?'),
        content: const Text(
          'ReoChi will save the budget, actual spending, item count and finish date in History. You can reuse this list later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep shopping'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Finish trip'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(repositoryProvider).finishTrip(trip.id);
      if (!mounted) return;
      setState(() => _selectedIndex = 3);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Trip saved to history')));
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not finish trip: $error')));
    }
  }

  Future<void> _startNewTrip(BuildContext context, {Trip? currentTrip}) async {
    final symbol = ref.read(currencySymbolProvider);
    final setup = await showTripSetupDialog(context, currencySymbol: symbol);
    // Cancel is deliberately a no-op: do not touch the current trip or History.
    if (setup == null || !context.mounted) return;

    if (currentTrip != null) {
      final canReplace = await _confirmDiscardIfNeeded(
        context,
        currentTrip,
        actionLabel: 'Discard & start new',
      );
      if (!canReplace || !context.mounted) return;
    }

    try {
      await ref
          .read(repositoryProvider)
          .startNewTrip(
            name: setup.name,
            budgetMinor: setup.budgetMinor,
            discardActiveTripId: currentTrip?.id,
          );
      if (!mounted) return;
      setState(() => _selectedIndex = 0);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not start trip: $error')));
    }
  }

  Future<void> _reuseTrip(
    BuildContext context,
    Trip sourceTrip, {
    Trip? currentTrip,
  }) async {
    final symbol = ref.read(currencySymbolProvider);
    final defaultName = '${sourceTrip.name} copy';
    final setup = await showTripSetupDialog(
      context,
      currencySymbol: symbol,
      initialName: defaultName.length > 80
          ? defaultName.substring(0, 80)
          : defaultName,
      initialBudgetMinor: sourceTrip.budget,
      title: 'Reuse shopping list',
    );
    // Closing the setup dialog with Cancel must not delete, finish, or replace anything.
    if (setup == null || !context.mounted) return;

    if (currentTrip != null) {
      final canReplace = await _confirmDiscardIfNeeded(
        context,
        currentTrip,
        actionLabel: 'Discard & reuse list',
      );
      if (!canReplace || !context.mounted) return;
    }

    try {
      await ref
          .read(repositoryProvider)
          .reuseTripList(
            sourceTripId: sourceTrip.id,
            name: setup.name,
            budgetMinor: setup.budgetMinor,
            discardActiveTripId: currentTrip?.id,
          );
      if (!mounted) return;
      setState(() => _selectedIndex = 0);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A fresh copy of that list is ready')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not reuse list: $error')));
    }
  }

  Future<bool> _confirmDiscardIfNeeded(
    BuildContext context,
    Trip currentTrip, {
    required String actionLabel,
  }) async {
    try {
      final currentItems = await ref.read(itemsProvider(currentTrip.id).future);
      if (!context.mounted) return false;

      // The untouched starter trip is discarded silently once the user confirms
      // the new/reused trip setup. It is never archived as a finished trip.
      final hasUserData = currentTrip.budget > 0 || currentItems.isNotEmpty;
      if (!hasUserData) return true;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Discard unfinished trip?'),
          content: const Text(
            'This trip has a budget or items but has not been finished. It will be deleted, not saved to History. '
            'To keep it, cancel and choose Finish trip first.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton.tonal(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(actionLabel),
            ),
          ],
        ),
      );
      return confirmed == true && context.mounted;
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not check the current trip: $error')),
        );
      }
      return false;
    }
  }
}

class _NoActiveTrip extends StatelessWidget {
  const _NoActiveTrip({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.shopping_basket_outlined,
                size: 62,
                color: colors.primary,
              ),
              const SizedBox(height: 14),
              Text(
                'No active trip',
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                'Your finished trip is safe in History. Start a new trip whenever you are ready to shop again.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onStart,
                icon: const Icon(Icons.add),
                label: const Text('Start a new trip'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
