import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../domain/money.dart';
import '../../domain/price_insight.dart';
import '../../domain/price_memory.dart';
import '../../providers.dart';

/// Overview of confirmed unit prices recorded while shopping.
///
/// This screen intentionally reads the local price-history stream rather than
/// the current trip, so it remains available between trips and after a trip is
/// deleted.
class PriceInsightsScreen extends ConsumerWidget {
  const PriceInsightsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final insightsAsync = ref.watch(priceInsightsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final currencySymbol = ref.watch(currencySymbolProvider);

    return insightsAsync.when(
      data: (insights) => categoriesAsync.when(
        data: (categories) => _PriceInsightsContent(
          insights: insights,
          categories: categories,
          currencySymbol: currencySymbol,
        ),
        loading: () => const Center(child: Text('Loading categories…')),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not load categories: $error'),
          ),
        ),
      ),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Could not load price insights: $error',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

class _PriceInsightsContent extends StatelessWidget {
  const _PriceInsightsContent({
    required this.insights,
    required this.categories,
    required this.currencySymbol,
  });

  final List<PriceInsight> insights;
  final List<Category> categories;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final observationCount = insights.fold<int>(
      0,
      (total, insight) => total + insight.observationCount,
    );

    if (insights.isEmpty) {
      return _EmptyPriceInsights(currencySymbol: currencySymbol);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
      children: [
        _InsightsIntroCard(
          productCount: insights.length,
          observationCount: observationCount,
        ),
        const SizedBox(height: 12),
        Text(
          'Your products',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        for (final insight in insights)
          _PriceInsightCard(
            insight: insight,
            category: _categoryFor(categories, insight.categoryId),
            currencySymbol: currencySymbol,
          ),
      ],
    );
  }
}

class _InsightsIntroCard extends StatelessWidget {
  const _InsightsIntroCard({
    required this.productCount,
    required this.observationCount,
  });

  final int productCount;
  final int observationCount;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.insights_rounded, color: colors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Know your usual prices',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w900),
                      ),
                      Text(
                        'A record of what you actually paid',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _SummaryMetric(
                    label: 'Products tracked',
                    value: productCount.toString(),
                    icon: Icons.inventory_2_outlined,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SummaryMetric(
                    label: 'Price checks',
                    value: observationCount.toString(),
                    icon: Icons.receipt_long_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Only confirmed cart prices are counted. Planned estimates and older saved prices are not backdated.',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: colors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
                ),
                Text(
                  label,
                  maxLines: 2,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PriceInsightCard extends StatelessWidget {
  const _PriceInsightCard({
    required this.insight,
    required this.category,
    required this.currencySymbol,
  });

  final PriceInsight insight;
  final Category? category;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final change = insight.changeSincePreviousMinor;
    final changeText = _priceChangeLabel(change, currencySymbol);
    final changeColor = change == null || change == 0
        ? colors.onSurfaceVariant
        : change > 0
        ? colors.error
        : colors.primary;
    final changeIcon = change == null || change == 0
        ? Icons.horizontal_rule_rounded
        : change > 0
        ? Icons.trending_up_rounded
        : Icons.trending_down_rounded;

    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PriceHistoryDetailScreen(
              insight: insight,
              categoryName: category?.name,
              currencySymbol: currencySymbol,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(15, 13, 13, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      displayPriceMemoryName(insight.normalizedName),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  if (category != null) ...[
                    const SizedBox(width: 8),
                    _CategoryPill(category: category!),
                  ],
                ],
              ),
              const SizedBox(height: 11),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Latest confirmed price',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: colors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          Money.formatMinorUnits(
                            insight.latestPriceMinor,
                            symbol: currencySymbol,
                          ),
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Icon(changeIcon, color: changeColor, size: 19),
                        Text(
                          changeText,
                          textAlign: TextAlign.end,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: changeColor,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 14,
                runSpacing: 5,
                children: [
                  _SmallPriceStat(
                    label: 'Average',
                    value: Money.formatMinorUnits(
                      insight.averagePriceMinor,
                      symbol: currencySymbol,
                    ),
                  ),
                  _SmallPriceStat(
                    label: 'Range',
                    value:
                        '${Money.formatMinorUnits(insight.lowestPriceMinor, symbol: currencySymbol)} – ${Money.formatMinorUnits(insight.highestPriceMinor, symbol: currencySymbol)}',
                  ),
                  _SmallPriceStat(
                    label: 'Checks',
                    value: insight.observationCount.toString(),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Last checked ${_formatDate(insight.lastObservedAt)}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SmallPriceStat extends StatelessWidget {
  const _SmallPriceStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$label ', style: TextStyle(color: color, fontSize: 11)),
        Text(
          value,
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({required this.category});

  final Category category;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(maxWidth: 116),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        '${category.icon} ${category.name}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: colors.onSecondaryContainer,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _EmptyPriceInsights extends StatelessWidget {
  const _EmptyPriceInsights({required this.currencySymbol});

  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.maxHeight > 40
                ? constraints.maxHeight - 40
                : 0,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.price_check_rounded,
                    size: 62,
                    color: colors.primary,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Your price history starts here',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'When you confirm an item’s actual price in the cart, ReoChi saves it here. Over time you’ll see the latest price, average, low and high.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Currency: $currencySymbol · Stored only on this device',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dated observations for one product, newest first.
class PriceHistoryDetailScreen extends ConsumerWidget {
  const PriceHistoryDetailScreen({
    required this.insight,
    required this.categoryName,
    required this.currencySymbol,
    super.key,
  });

  final PriceInsight insight;
  final String? categoryName;
  final String currencySymbol;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(
      priceHistoryProvider(insight.normalizedName),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(displayPriceMemoryName(insight.normalizedName)),
      ),
      body: historyAsync.when(
        data: (history) => _PriceHistoryTimeline(
          insight: insight,
          history: history,
          categoryName: categoryName,
          currencySymbol: currencySymbol,
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not load price history: $error'),
          ),
        ),
      ),
    );
  }
}

class _PriceHistoryTimeline extends StatelessWidget {
  const _PriceHistoryTimeline({
    required this.insight,
    required this.history,
    required this.categoryName,
    required this.currencySymbol,
  });

  final PriceInsight insight;
  final List<PriceHistory> history;
  final String? categoryName;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) {
      return const Center(child: Text('No price observations found.'));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Price overview',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (categoryName != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    categoryName!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _DetailPriceMetric(
                        label: 'Latest',
                        value: insight.latestPriceMinor,
                        currencySymbol: currencySymbol,
                        emphasize: true,
                      ),
                    ),
                    Expanded(
                      child: _DetailPriceMetric(
                        label: 'Average',
                        value: insight.averagePriceMinor,
                        currencySymbol: currencySymbol,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: _DetailPriceMetric(
                        label: 'Lowest',
                        value: insight.lowestPriceMinor,
                        currencySymbol: currencySymbol,
                      ),
                    ),
                    Expanded(
                      child: _DetailPriceMetric(
                        label: 'Highest',
                        value: insight.highestPriceMinor,
                        currencySymbol: currencySymbol,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Text(
                'Price timeline',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
              ),
            ),
            Text(
              '${history.length} ${history.length == 1 ? 'check' : 'checks'}',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (var index = 0; index < history.length; index++)
          _PriceObservationTile(
            observation: history[index],
            isLatest: index == 0,
            currencySymbol: currencySymbol,
          ),
      ],
    );
  }
}

class _DetailPriceMetric extends StatelessWidget {
  const _DetailPriceMetric({
    required this.label,
    required this.value,
    required this.currencySymbol,
    this.emphasize = false,
  });

  final String label;
  final int value;
  final String currencySymbol;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          Money.formatMinorUnits(value, symbol: currencySymbol),
          style:
              (emphasize
                      ? Theme.of(context).textTheme.titleLarge
                      : Theme.of(context).textTheme.titleMedium)
                  ?.copyWith(fontWeight: FontWeight.w900),
        ),
      ],
    );
  }
}

class _PriceObservationTile extends StatelessWidget {
  const _PriceObservationTile({
    required this.observation,
    required this.isLatest,
    required this.currencySymbol,
  });

  final PriceHistory observation;
  final bool isLatest;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: isLatest
              ? colors.primaryContainer
              : colors.surfaceContainerHighest,
          child: Icon(
            isLatest ? Icons.check_rounded : Icons.history_rounded,
            color: isLatest ? colors.primary : colors.onSurfaceVariant,
          ),
        ),
        title: Text(
          Money.formatMinorUnits(
            observation.priceMinor,
            symbol: currencySymbol,
          ),
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
        ),
        subtitle: Text(
          '${_formatDateTime(observation.observedAt)}\n${observation.tripId == null ? 'Trip no longer available' : 'Trip #${observation.tripId}'}',
        ),
        isThreeLine: true,
        trailing: isLatest ? const Chip(label: Text('Latest')) : null,
      ),
    );
  }
}

Category? _categoryFor(List<Category> categories, int? categoryId) {
  if (categoryId == null) return null;
  for (final category in categories) {
    if (category.id == categoryId) return category;
  }
  return null;
}

String _priceChangeLabel(int? changeMinor, String currencySymbol) {
  if (changeMinor == null) return 'First check';
  if (changeMinor == 0) return 'No change';
  final direction = changeMinor > 0 ? 'Up' : 'Down';
  return '$direction ${Money.formatMinorUnits(changeMinor.abs(), symbol: currencySymbol)}';
}

String _formatDate(DateTime dateTime) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final local = dateTime.toLocal();
  return '${months[local.month - 1]} ${local.day}, ${local.year}';
}

String _formatDateTime(DateTime dateTime) {
  final local = dateTime.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = local.hour < 12 ? 'AM' : 'PM';
  return '${_formatDate(local)} · $hour:$minute $period';
}
