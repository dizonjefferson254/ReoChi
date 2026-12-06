import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/app_backup_store.dart';
import '../../providers.dart';
import 'app_backup_manager_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(appSettingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: settingsAsync.when(
        data: (settings) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Theme.of(context).colorScheme.primary,
                    Theme.of(context).colorScheme.secondary,
                  ],
                ),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: const Icon(
                      Icons.pets_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ReoChi',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                              ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Your shopping companion',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Colors.white.withValues(alpha: 0.9),
                              ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text('Appearance', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Theme'),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          avatar: const Icon(Icons.phone_android, size: 18),
                          label: const Text('System'),
                          selected: settings.themeMode == 'system',
                          onSelected: (_) => _saveTheme(context, ref, 'system'),
                        ),
                        ChoiceChip(
                          avatar: const Icon(
                            Icons.light_mode_outlined,
                            size: 18,
                          ),
                          label: const Text('Light'),
                          selected: settings.themeMode == 'light',
                          onSelected: (_) => _saveTheme(context, ref, 'light'),
                        ),
                        ChoiceChip(
                          avatar: const Icon(
                            Icons.dark_mode_outlined,
                            size: 18,
                          ),
                          label: const Text('Dark'),
                          selected: settings.themeMode == 'dark',
                          onSelected: (_) => _saveTheme(context, ref, 'dark'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text('Money', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.currency_exchange),
                title: const Text('Currency symbol'),
                subtitle: Text('Currently ${settings.currencySymbol}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    _editCurrency(context, ref, settings.currencySymbol),
              ),
            ),
            const SizedBox(height: 20),
            Text('Data', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.backup_outlined),
                title: const Text('Full backup & restore'),
                subtitle: const Text(
                  'Protect active trips, history, categories, saved prices and preferences.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AppBackupManagerScreen(
                      store: AppBackupStore(ref.read(databaseProvider)),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: Icon(
                  Icons.delete_sweep_outlined,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: const Text('Clear all trip data'),
                subtitle: const Text(
                  'Deletes active trips, finished history, grocery items and saved price records. Keeps settings and categories.',
                ),
                onTap: () => _confirmClearData(context, ref),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'ReoChi stores your trips and preferences on this device. No account or internet connection is required.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        loading: () => const Center(child: Text('Loading settings…')),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Could not load settings: $error',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _saveTheme(
    BuildContext context,
    WidgetRef ref,
    String mode,
  ) async {
    try {
      await ref.read(repositoryProvider).updateThemeMode(mode);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save theme: $error')));
    }
  }

  Future<void> _editCurrency(
    BuildContext context,
    WidgetRef ref,
    String currentSymbol,
  ) async {
    final symbol = await showDialog<String>(
      context: context,
      builder: (_) => _CurrencySymbolDialog(initialSymbol: currentSymbol),
    );
    if (symbol == null || !context.mounted) return;

    try {
      await ref.read(repositoryProvider).updateCurrencySymbol(symbol);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save currency: $error')),
      );
    }
  }

  Future<void> _confirmClearData(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const Text('Clear all trip data?'),
        content: const Text(
          'This permanently deletes every active trip, finished trip, grocery item and saved price record. Your currency, theme and categories will be kept. A fresh empty trip will be created.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Clear trip data'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(repositoryProvider).clearAllTripData();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Trip data cleared. Your settings and categories were kept.',
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not clear trip data: $error')),
      );
    }
  }
}

class _CurrencyChoice {
  const _CurrencyChoice({
    required this.symbol,
    required this.name,
    required this.example,
  });

  final String symbol;
  final String name;
  final String example;
}

class _CurrencySymbolDialog extends StatefulWidget {
  const _CurrencySymbolDialog({required this.initialSymbol});

  final String initialSymbol;

  @override
  State<_CurrencySymbolDialog> createState() => _CurrencySymbolDialogState();
}

class _CurrencySymbolDialogState extends State<_CurrencySymbolDialog> {
  static const _choices = <_CurrencyChoice>[
    _CurrencyChoice(
      symbol: '₱',
      name: 'Philippine Peso',
      example: '₱ 1,234.56',
    ),
    _CurrencyChoice(symbol: r'$', name: 'US Dollar', example: r'$ 1,234.56'),
    _CurrencyChoice(symbol: '€', name: 'Euro', example: '€ 1,234.56'),
    _CurrencyChoice(
      symbol: 'PHP',
      name: 'Philippine Peso (code)',
      example: 'PHP 1,234.56',
    ),
  ];

  late String _selectedSymbol;

  @override
  void initState() {
    super.initState();
    _selectedSymbol =
        _choices.any((choice) => choice.symbol == widget.initialSymbol)
        ? widget.initialSymbol
        : _choices.first.symbol;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      scrollable: true,
      title: const Text('Choose currency'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final choice in _choices)
            ListTile(
              contentPadding: EdgeInsets.zero,
              selected: _selectedSymbol == choice.symbol,
              leading: Icon(
                _selectedSymbol == choice.symbol
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: _selectedSymbol == choice.symbol
                    ? colors.primary
                    : colors.onSurfaceVariant,
              ),
              title: Row(
                children: [
                  SizedBox(
                    width: 48,
                    child: Text(
                      choice.symbol,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      choice.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              subtitle: Text(choice.example),
              onTap: () => setState(() => _selectedSymbol = choice.symbol),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_selectedSymbol),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
