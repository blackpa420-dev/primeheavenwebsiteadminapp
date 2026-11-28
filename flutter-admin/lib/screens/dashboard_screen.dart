// Prime Heaven Admin — Dashboard.
//
// Mirrors the web Admin App's Dashboard: 4 stat cards, sales chart with
// Day / Week / Month ranges, order pipeline, best sellers (revenue from
// order_items — never from products.sold_count), low stock, sales by
// category, payments breakdown, recent orders. All numbers are computed
// client-side by AdminApi.getDashboard().
//
// Dashboard fixes (2026-11-28, same 4 as the web fix): the Day/Week/Month
// range control lives inside the Sales card as a full-width 3-segment
// control (selected = brand violet + white text) so the header row can
// never overflow; pull-to-refresh (RefreshIndicator) + skeleton loading
// instead of the full-screen spinner and the manual refresh button;
// stat cards are 2 columns even on phones; chart labels never wrap
// vertically and an all-zero range shows an empty state.

import 'dart:math' as math;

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
    // First load and every refresh show the skeleton, never the old
    // full-screen spinner. A failed refresh keeps the old data visible
    // and reports the failure as a snackbar instead of wiping the page.
    final hadData = _data != null;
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
      if (hadData) showError(context, e);
    }
  }

  void _setRange(String range) {
    if (range == _range) return;
    setState(() => _range = range);
    _load();
  }

  /// '৳12,450 revenue · 8 orders · Last 14 days' — the clear summary line
  /// under the range control (replaces the old overflowed text).
  String _rangeSummary(DashboardData data) {
    final revenue = data.chart.fold<int>(0, (a, p) => a + p.revenue);
    final orders = data.chart.fold<int>(0, (a, p) => a + p.orders);
    final rangeLabel = _range == 'week'
        ? 'Last 8 weeks'
        : _range == 'month'
            ? 'Last 6 months'
            : 'Last 14 days';
    return '${formatTaka(revenue)} revenue · $orders orders · $rangeLabel';
  }

  /// True when the range has no sales at all: the chart would be flat
  /// 2px bars in a big empty box, so the card shows an empty state.
  bool _chartIsEmpty(DashboardData data) {
    if (data.chart.isEmpty) return true;
    final maxRevenue = data.chart
        .map((p) => p.revenue)
        .fold<int>(0, (a, b) => a > b ? a : b);
    final totalOrders = data.chart.fold<int>(0, (a, p) => a + p.orders);
    return maxRevenue == 0 && totalOrders == 0;
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final mq = MediaQuery.of(context);
    final isWide = width >= 900;
    // The dashboard lives inside the scaffold's SingleChildScrollView
    // (common.dart, untouched by this change). A RefreshIndicator must
    // wrap a scrollable, so the dashboard brings its own ListView sized
    // to exactly the visible height: the outer scroll view then has
    // nothing to scroll, and this ListView is the one scrollable, so
    // pull-to-refresh works.
    final chrome = isWide ? 72.0 : kToolbarHeight + mq.padding.top;
    final listHeight =
        math.max(240.0, mq.size.height - chrome - AppSpacing.page * 2);
    // Two stat columns even on phones (390px): 4 compact cards in 2 rows.
    final statColumns = width > 1100 ? 4 : 2;
    final twoCol = isWide;
    final contentWidth = width - AppSpacing.page * 2;
    final statCardWidth =
        (contentWidth - AppSpacing.md * (statColumns - 1)) / statColumns;
    // Compact cards are ~124px tall (label + value + 2-line delta).
    final statAspect = statCardWidth / 124;

    final List<Widget> children;
    if (_loading || (_error != null && _data == null)) {
      // First load, refresh, or a failed first load: skeleton (or the
      // error view with retry) — never the old full-screen spinner.
      children = _error != null && _data == null
          ? [ErrorView(message: _error!, onRetry: _load)]
          : _skeletonChildren(statColumns, statAspect);
    } else {
      children =
          _dashboardChildren(_data!, statColumns, statAspect, twoCol);
    }

    return SizedBox(
      height: listHeight,
      child: RefreshIndicator(
        onRefresh: _load,
        color: AppColors.accent,
        backgroundColor: AppColors.surface,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: children,
        ),
      ),
    );
  }

  /// The loaded dashboard, as ListView children.
  List<Widget> _dashboardChildren(DashboardData data, int statColumns,
      double statAspect, bool twoCol) {
    return [
      // Stat cards.
      GridView.count(
        crossAxisCount: statColumns,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: AppSpacing.md,
        crossAxisSpacing: AppSpacing.md,
        childAspectRatio: statAspect,
        children: [
            _CompactStatCard(
              label: 'Orders today',
              value: '${data.ordersToday}',
              delta:
                  '${data.ordersChangePct >= 0 ? '+' : ''}${data.ordersChangePct.toStringAsFixed(0)}% vs yesterday',
              icon: PhosphorIconsFill.receipt,
            ),
            _CompactStatCard(
              label: 'Revenue today',
              value: formatTaka(data.revenueToday),
              delta: 'Excludes cancelled orders',
              icon: PhosphorIconsFill.currencyInr,
            ),
            _CompactStatCard(
              label: 'Pending orders',
              value: '${data.pendingCount}',
              delta: 'Needs confirmation',
              icon: PhosphorIconsFill.clock,
            ),
            _CompactStatCard(
              label: 'Low stock',
              value: '${data.lowStockCount}',
              delta: 'At or below threshold',
              icon: PhosphorIconsFill.warning,
              iconColor: AppColors.warn,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        // Sales chart. The range control lives inside this card as a
        // full-width 3-segment row, so the header can never overflow.
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(
                title: 'Sales',
                subtitle: 'Revenue and orders for the selected range',
              ),
              _RangeSelector(range: _range, onChanged: _setRange),
              const SizedBox(height: AppSpacing.sm),
              Text(_rangeSummary(data), style: AppTextStyles.caption),
              const SizedBox(height: AppSpacing.md),
              if (_chartIsEmpty(data))
                const EmptyState(
                  icon: PhosphorIconsFill.chartBar,
                  title: 'No sales in this range yet',
                  subtitle:
                      'No orders came in during this range. Try another range.',
                )
              else ...[
                _BarChart(points: data.chart),
                const SizedBox(height: AppSpacing.sm),
                const Text(
                  'Bars show revenue · the number under each bar is the order count.',
                  style: AppTextStyles.caption,
                ),
              ],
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
      ];
    }

  /// Skeleton layout shown on first load and during refresh: grey
  /// placeholder blocks matching the stat cards, chart card and
  /// pipeline card shapes.
  List<Widget> _skeletonChildren(int statColumns, double statAspect) {
    return [
      GridView.count(
        crossAxisCount: statColumns,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: AppSpacing.md,
        crossAxisSpacing: AppSpacing.md,
        childAspectRatio: statAspect,
        children: const [
          _SkeletonStatCard(),
          _SkeletonStatCard(),
          _SkeletonStatCard(),
          _SkeletonStatCard(),
        ],
      ),
      const SizedBox(height: AppSpacing.lg),
      const AdminCard(child: _SkeletonSalesCard()),
      const SizedBox(height: AppSpacing.lg),
      const AdminCard(child: _SkeletonPipelineCard()),
    ];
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
/// Bars show revenue; the number under each bar is the order count
/// (explained by the legend line in the Sales card). Labels never wrap:
/// on the 14-point day range only the day number is shown, and only
/// every 3rd label, so nothing truncates to '1...' or breaks into
/// 'or / de / rs' the way '12 orders' did in a ~20px column.
class _BarChart extends StatelessWidget {
  final List<ChartPoint> points;
  const _BarChart({required this.points});

  @override
  Widget build(BuildContext context) {
    final maxRevenue =
        points.map((p) => p.revenue).fold<int>(0, (a, b) => a > b ? a : b);
    // Narrow columns (day range = 14 points) cannot fit '28/11': show
    // the day number only, and only every 3rd label. Week ('W1') and
    // month ('11/26') labels are short enough to show for every point.
    final labelStep = points.length > 10 ? 3 : 1;
    String shortLabel(ChartPoint p) {
      if (points.length <= 10) return p.label;
      final slash = p.label.indexOf('/');
      return slash > 0 ? p.label.substring(0, slash) : p.label;
    }

    return SizedBox(
      height: 200,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < points.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      points[i].revenue > 0
                          ? formatCompact(points[i].revenue)
                          : '',
                      style: AppTextStyles.caption,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: maxRevenue == 0
                          ? 2
                          : (points[i].revenue / maxRevenue * 120)
                              .clamp(2.0, 120.0),
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      (i % labelStep == 0 || i == points.length - 1)
                          ? shortLabel(points[i])
                          : '',
                      style: AppTextStyles.caption,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${points[i].orders}',
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.faint),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Full-width Day / Week / Month control. Custom-built (not
/// SegmentedButton) so the selected segment's colours are explicit:
/// brand violet background with white text and check — the old
/// SegmentedButton rendered black text on its dark selected segment.
class _RangeSelector extends StatelessWidget {
  final String range;
  final ValueChanged<String> onChanged;
  const _RangeSelector({required this.range, required this.onChanged});

  static const _options = [
    ('day', 'Day'),
    ('week', 'Week'),
    ('month', 'Month'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Row(
        children: [
          for (final option in _options)
            Expanded(child: _segment(option.$1, option.$2)),
        ],
      ),
    );
  }

  Widget _segment(String value, String label) {
    final selected = value == range;
    return InkWell(
      onTap: () => onChanged(value),
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: Container(
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected)
              const Icon(PhosphorIconsBold.check,
                  size: 16, color: Colors.white),
            if (selected) const SizedBox(width: 4),
            Text(
              label,
              style: AppTextStyles.label.copyWith(
                color: selected ? Colors.white : AppColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact version of the shared StatCard (which lives in common.dart
/// and cannot change here): smaller padding, and on narrow cards
/// (~171px on a 390px phone) a smaller icon tile and value size so
/// nothing clips. Content: label + big value + delta line + icon tile.
class _CompactStatCard extends StatelessWidget {
  final String label;
  final String value;
  final String? delta;
  final IconData icon;
  final Color? iconColor;
  const _CompactStatCard({
    super.key,
    required this.label,
    required this.value,
    this.delta,
    required this.icon,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      padding: const EdgeInsets.all(12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 200;
          final tile = narrow ? 32.0 : AppSpacing.iconTile;
          final iconSize = narrow ? 20.0 : AppSpacing.iconSize;
          final valueStyle = narrow
              ? AppTextStyles.statValue
                  .copyWith(fontSize: 22, height: 26 / 22)
              : AppTextStyles.statValue;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label,
                        style: AppTextStyles.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text(value,
                        style: valueStyle,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis),
                    if (delta != null) ...[
                      const SizedBox(height: 4),
                      Text(delta!,
                          style: AppTextStyles.caption,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: tile,
                height: tile,
                decoration: BoxDecoration(
                  color: AppColors.accentSoft,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Icon(icon,
                    size: iconSize, color: iconColor ?? AppColors.accent),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Grey placeholder block for the skeleton layout.
class _SkeletonBlock extends StatelessWidget {
  final double height;
  final double widthFactor;
  const _SkeletonBlock({required this.height, this.widthFactor = 1});

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: widthFactor,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: AppColors.raised,
          borderRadius: BorderRadius.circular(AppRadii.sm),
        ),
      ),
    );
  }
}

class _SkeletonStatCard extends StatelessWidget {
  const _SkeletonStatCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminCard(
      padding: EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SkeletonBlock(height: 14, widthFactor: 0.6),
          SizedBox(height: 8),
          _SkeletonBlock(height: 26, widthFactor: 0.5),
          SizedBox(height: 8),
          _SkeletonBlock(height: 12, widthFactor: 0.8),
        ],
      ),
    );
  }
}

class _SkeletonSalesCard extends StatelessWidget {
  const _SkeletonSalesCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SkeletonBlock(height: 20, widthFactor: 0.4),
        SizedBox(height: 8),
        _SkeletonBlock(height: 14, widthFactor: 0.7),
        SizedBox(height: 16),
        _SkeletonBlock(height: 40),
        SizedBox(height: 16),
        _SkeletonBlock(height: 140),
      ],
    );
  }
}

class _SkeletonPipelineCard extends StatelessWidget {
  const _SkeletonPipelineCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SkeletonBlock(height: 20, widthFactor: 0.45),
        const SizedBox(height: 12),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: const [
            SizedBox(
                width: 120, child: _SkeletonBlock(height: 32)),
            SizedBox(
                width: 140, child: _SkeletonBlock(height: 32)),
            SizedBox(
                width: 110, child: _SkeletonBlock(height: 32)),
          ],
        ),
      ],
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
