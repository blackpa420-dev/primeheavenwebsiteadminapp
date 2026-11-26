// Prime Heaven Admin — Dashboard.
//
// Mirrors the web Admin App's Dashboard: 4 stat cards, sales chart with
// Day / Week / Month ranges, order pipeline, best sellers (revenue from
// order_items — never from products.sold_count), low stock, sales by
// category, payments breakdown, recent orders. All numbers are computed
// client-side by AdminApi.getDashboard().

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../services/admin_api.dart';
import '../supabase_client.dart';
import '../theme.dart';
import '../widgets/common.dart';

class DashboardScreen extends StatefulWidget {
  final void Function(int orderId)? onOpenOrder;
  const DashboardScreen({super.key, this.onOpenOrder});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _range = 'day'; // day | week | month
  DashboardData? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await AdminApi.getDashboard(_range);
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is SupabaseException ? e.message : e.toString();
        _loading = false;
      });
    }
  }

  void _setRange(String range) {
    if (range == _range) return;
    setState(() => _range = range);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView();
    if (_error != null) {
      return ErrorView(message: _error!, onRetry: _load);
    }
    final data = _data!;
    final width = MediaQuery.of(context).size.width;
    final statColumns = width > 1100 ? 4 : (width > 700 ? 2 : 1);
    final twoCol = width > 900;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Range selector.
        Row(
          children: [
            const Text('Sales', style: AppTextStyles.sectionTitle),
            const Spacer(),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'day', label: Text('Day')),
                ButtonSegment(value: 'week', label: Text('Week')),
                ButtonSegment(value: 'month', label: Text('Month')),
              ],
              selected: {_range},
              onSelectionChanged: (s) => _setRange(s.first),
            ),
            const SizedBox(width: AppSpacing.sm),
            IconButton(
              onPressed: _load,
              icon: const Icon(PhosphorIconsBold.arrowClockwise),
              tooltip: 'Refresh',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        // Stat cards.
        GridView.count(
          crossAxisCount: statColumns,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: AppSpacing.md,
          crossAxisSpacing: AppSpacing.md,
          childAspectRatio: 2.4,
          children: [
            StatCard(
              label: 'Orders today',
              value: '${data.ordersToday}',
              delta:
                  '${data.ordersChangePct >= 0 ? '+' : ''}${data.ordersChangePct.toStringAsFixed(0)}% vs yesterday',
              icon: PhosphorIconsFill.receipt,
            ),
            StatCard(
              label: 'Revenue today',
              value: formatTaka(data.revenueToday),
              delta: 'Excludes cancelled orders',
              icon: PhosphorIconsFill.currencyInr,
            ),
            StatCard(
              label: 'Pending orders',
              value: '${data.pendingCount}',
              delta: 'Needs confirmation',
              icon: PhosphorIconsFill.clock,
            ),
            StatCard(
              label: 'Low stock',
              value: '${data.lowStockCount}',
              delta: 'At or below threshold',
              icon: PhosphorIconsFill.warning,
              iconColor: AppColors.warn,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        // Sales chart.
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(
                title: 'Sales',
                subtitle: 'Revenue and orders for the selected range',
              ),
              if (data.chart.isEmpty)
                const EmptyState(
                  icon: PhosphorIconsFill.chartBar,
                  title: 'No sales yet',
                  subtitle: 'Sales will appear here once orders come in.',
                )
              else
                _BarChart(points: data.chart),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        // Pipeline.
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(title: 'Order pipeline'),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final entry in data.pipeline.entries)
                    _PipelineChip(
                      label: entry.key,
                      count: entry.value,
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        // Best sellers + low stock (side by side on wide screens).
        if (twoCol)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _BestSellersCard(data: data)),
              const SizedBox(width: AppSpacing.lg),
              Expanded(child: _LowStockCard(data: data)),
            ],
          )
        else ...[
          _BestSellersCard(data: data),
          const SizedBox(height: AppSpacing.lg),
          _LowStockCard(data: data),
        ],
        const SizedBox(height: AppSpacing.lg),
        // Category sales + payments breakdown.
        if (twoCol)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _CategorySalesCard(data: data)),
              const SizedBox(width: AppSpacing.lg),
              Expanded(child: _PaymentsCard(data: data)),
            ],
          )
        else ...[
          _CategorySalesCard(data: data),
          const SizedBox(height: AppSpacing.lg),
          _PaymentsCard(data: data),
        ],
        const SizedBox(height: AppSpacing.lg),
        // Recent orders.
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(title: 'Recent orders'),
              if (data.recentOrders.isEmpty)
                const EmptyState(
                  icon: PhosphorIconsFill.receipt,
                  title: 'No orders yet',
                  subtitle:
                      'Orders from primeheaven.site will appear here.',
                )
              else
                for (final order in data.recentOrders)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: AppSpacing.iconTile,
                      height: AppSpacing.iconTile,
                      decoration: BoxDecoration(
                        color: AppColors.accentSoft,
                        borderRadius:
                            BorderRadius.circular(AppRadii.md),
                      ),
                      child: const Icon(
                        PhosphorIconsFill.receipt,
                        size: AppSpacing.iconSize,
                        color: AppColors.accent,
                      ),
                    ),
                    title: Text(order.number,
                        style: AppTextStyles.bodyBold),
                    subtitle: Text(
                      '${order.customerName} · ${order.createdAt != null ? timeAgo(order.createdAt!) : ''}',
                      style: AppTextStyles.bodySmall,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(formatTaka(order.total),
                            style: AppTextStyles.bodyBold),
                        const SizedBox(width: AppSpacing.sm),
                        StatusChip(order.status),
                      ],
                    ),
                    onTap: widget.onOpenOrder == null
                        ? null
                        : () => widget.onOpenOrder!(order.id),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PipelineChip extends StatelessWidget {
  final String label;
  final int count;
  const _PipelineChip({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    final color = statusColor(label);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        '${label[0].toUpperCase()}${label.substring(1)} · $count',
        style: AppTextStyles.label.copyWith(color: color),
      ),
    );
  }
}

/// Simple bar chart drawn with plain Containers — no chart package.
/// Bars show revenue; the order count sits under each label.
class _BarChart extends StatelessWidget {
  final List<ChartPoint> points;
  const _BarChart({required this.points});

  @override
  Widget build(BuildContext context) {
    final maxRevenue =
        points.map((p) => p.revenue).fold<int>(0, (a, b) => a > b ? a : b);
    return SizedBox(
      height: 200,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final p in points)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      p.revenue > 0 ? formatCompact(p.revenue) : '',
                      style: AppTextStyles.caption,
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: maxRevenue == 0
                          ? 2
                          : (p.revenue / maxRevenue * 120)
                              .clamp(2.0, 120.0),
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(p.label,
                        style: AppTextStyles.caption,
                        overflow: TextOverflow.ellipsis),
                    Text('${p.orders} orders',
                        style: AppTextStyles.caption
                            .copyWith(color: AppColors.faint)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String formatCompact(int value) {
  if (value >= 100000) return '${(value / 100000).toStringAsFixed(1)}L';
  if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)}k';
  return '$value';
}

class _BestSellersCard extends StatelessWidget {
  final DashboardData data;
  const _BestSellersCard({required this.data});

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Best sellers',
            subtitle: 'By revenue from order items',
          ),
          if (data.bestSellers.isEmpty)
            const EmptyState(
              icon: PhosphorIconsFill.trophy,
              title: 'No sales yet',
              subtitle: 'Best sellers are ranked once orders come in.',
            )
          else
            for (var i = 0; i < data.bestSellers.length; i++) ...[
              _BestSellerRow(
                  rank: i + 1, seller: data.bestSellers[i]),
              if (i < data.bestSellers.length - 1)
                const Divider(height: 1),
            ],
        ],
      ),
    );
  }
}

class _BestSellerRow extends StatelessWidget {
  final int rank;
  final BestSeller seller;
  const _BestSellerRow({required this.rank, required this.seller});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.accentSoft,
              borderRadius: BorderRadius.circular(AppRadii.sm),
            ),
            child: Text('$rank',
                style: AppTextStyles.bodyBold
                    .copyWith(color: AppColors.accent)),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(seller.name,
                    style: AppTextStyles.bodyBold,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text('${seller.sold} sold',
                    style: AppTextStyles.caption),
              ],
            ),
          ),
          Text(formatTaka(seller.revenue),
              style: AppTextStyles.bodyBold),
        ],
      ),
    );
  }
}

class _LowStockCard extends StatelessWidget {
  final DashboardData data;
  const _LowStockCard({required this.data});

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Low stock',
            subtitle: 'Products at or below the threshold',
          ),
          if (data.lowStockItems.isEmpty)
            const EmptyState(
              icon: PhosphorIconsFill.package,
              title: 'Stock looks fine',
              subtitle: 'No product is at or below the low-stock level.',
            )
          else
            for (final p in data.lowStockItems)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(p.nameEn,
                          style: AppTextStyles.body,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.warnSoft,
                        borderRadius:
                            BorderRadius.circular(AppRadii.pill),
                      ),
                      child: Text(
                        p.stock <= 0
                            ? 'Out of stock'
                            : '${p.stock} left',
                        style: AppTextStyles.labelSmall
                            .copyWith(color: AppColors.warn),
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

class _CategorySalesCard extends StatelessWidget {
  final DashboardData data;
  const _CategorySalesCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final maxRevenue = data.categorySales.isEmpty
        ? 0
        : data.categorySales
            .map((c) => c.revenue)
            .reduce((a, b) => a > b ? a : b);
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(title: 'Sales by category'),
          if (data.categorySales.isEmpty)
            const EmptyState(
              icon: PhosphorIconsFill.chartBar,
              title: 'No sales yet',
              subtitle: 'Category sales appear once orders come in.',
            )
          else
            for (final c in data.categorySales)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(c.category,
                              style: AppTextStyles.bodyBold),
                        ),
                        Text(formatTaka(c.revenue),
                            style: AppTextStyles.bodyBold),
                      ],
                    ),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: maxRevenue == 0
                          ? 0
                          : c.revenue / maxRevenue,
                      backgroundColor: AppColors.raised,
                      color: AppColors.accent,
                      minHeight: 8,
                      borderRadius:
                          BorderRadius.circular(AppRadii.pill),
                    ),
                    Text('${c.orders} items',
                        style: AppTextStyles.caption),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _PaymentsCard extends StatelessWidget {
  final DashboardData data;
  const _PaymentsCard({required this.data});

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(title: 'Payments by method'),
          if (data.paymentBreakdown.isEmpty)
            const EmptyState(
              icon: PhosphorIconsFill.wallet,
              title: 'No payments yet',
              subtitle: 'Payment totals appear once orders are paid.',
            )
          else
            for (final p in data.paymentBreakdown)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(paymentMethodLabel(p.method),
                              style: AppTextStyles.bodyBold),
                          Text('${p.orders} orders',
                              style: AppTextStyles.caption),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(formatTaka(p.paid),
                            style: AppTextStyles.bodyBold
                                .copyWith(color: AppColors.good)),
                        if (p.unpaid > 0)
                          Text('${formatTaka(p.unpaid)} unpaid',
                              style: AppTextStyles.caption
                                  .copyWith(color: AppColors.bad)),
                      ],
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
