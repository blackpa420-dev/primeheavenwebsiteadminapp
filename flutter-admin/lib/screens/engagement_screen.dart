// Prime Heaven Admin — Engagement.
//
// One scroll, four sections: stock alerts, abandoned carts, loyalty &
// referral, and recently viewed. Every section loads on its own, so one
// failing list never hides the other three. No demo data: the database
// starts empty and each section has its own empty state. Returns only
// page content; main.dart wraps this screen in AdminScaffold.
//
// NOTES on the models (see models.dart):
//   * StockAlert has a phone, no email — the row shows the phone.
//   * AbandonedCart.lastActive is a String, parsed to a DateTime for
//     timeAgo; the raw value is shown if it does not parse.
//   * RecentlyViewed has a viewer name, no phone — the row shows the name.

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models.dart';
import '../services/admin_api.dart';
import '../theme.dart';
import '../widgets/common.dart';

class EngagementScreen extends StatefulWidget {
  const EngagementScreen({super.key});

  @override
  State<EngagementScreen> createState() => _EngagementScreenState();
}

class _EngagementScreenState extends State<EngagementScreen> {
  List<StockAlert>? _alerts;
  String? _alertsError;

  List<AbandonedCart>? _carts;
  String? _cartsError;

  List<Customer>? _loyalty;
  String? _loyaltyError;

  List<RecentlyViewed>? _viewed;
  String? _viewedError;

  @override
  void initState() {
    super.initState();
    _loadAlerts();
    _loadCarts();
    _loadLoyalty();
    _loadViewed();
  }

  Future<void> _loadAlerts() async {
    setState(() => _alertsError = null);
    try {
      final alerts = await AdminApi.listStockAlerts();
      if (!mounted) return;
      setState(() => _alerts = alerts);
    } catch (e) {
      if (!mounted) return;
      setState(() => _alertsError = e.toString());
    }
  }

  Future<void> _loadCarts() async {
    setState(() => _cartsError = null);
    try {
      final carts = await AdminApi.listAbandonedCarts();
      if (!mounted) return;
      setState(() => _carts = carts);
    } catch (e) {
      if (!mounted) return;
      setState(() => _cartsError = e.toString());
    }
  }

  Future<void> _loadLoyalty() async {
    setState(() => _loyaltyError = null);
    try {
      final customers = await AdminApi.listLoyaltyCustomers();
      if (!mounted) return;
      setState(() => _loyalty = customers);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loyaltyError = e.toString());
    }
  }

  Future<void> _loadViewed() async {
    setState(() => _viewedError = null);
    try {
      final viewed = await AdminApi.listRecentlyViewed();
      if (!mounted) return;
      setState(() => _viewed = viewed);
    } catch (e) {
      if (!mounted) return;
      setState(() => _viewedError = e.toString());
    }
  }

  Future<void> _markAlertNotified(StockAlert alert) async {
    try {
      await AdminApi.markStockAlertNotified(alert.id);
      await _loadAlerts();
      if (mounted) showSuccess(context, 'Marked as notified.');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  /// wa.me needs the international form: a leading 0 becomes 880.
  String _waPhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('0')) return '880${digits.substring(1)}';
    return digits;
  }

  Future<void> _remindCart(AbandonedCart cart) async {
    final phone = _waPhone(cart.phone);
    if (phone.isEmpty) {
      showError(context, 'No phone number for this cart.');
      return;
    }
    const message =
        'আসসালামু আলাইকুম! Prime Heaven থেকে বলছি। আপনার কার্টে কিছু পণ্য রয়ে গেছে — অর্ডারটি সম্পূর্ণ করতে চাইলে জানাবেন। ধন্যবাদ!';
    final uri = Uri.parse(
      'https://wa.me/$phone?text=${Uri.encodeComponent(message)}',
    );
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened) {
      if (mounted) showError(context, 'Could not open WhatsApp.');
      return;
    }
    try {
      await AdminApi.markCartReminded(cart.id);
      await _loadCarts();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  String _lastActiveLabel(AbandonedCart cart) {
    final parsed = DateTime.tryParse(cart.lastActive);
    if (parsed != null) return timeAgo(parsed);
    return cart.lastActive;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(
                title: 'Stock alerts',
                subtitle: 'Customers waiting to be told a product is back.',
              ),
              _sectionBody<StockAlert>(
                items: _alerts,
                error: _alertsError,
                onRetry: _loadAlerts,
                emptyIcon: PhosphorIconsFill.package,
                emptyTitle: 'No stock alerts',
                emptySubtitle:
                    'Customers asking to be notified will appear here.',
                rowBuilder: _alertRow,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s200),
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(
                title: 'Abandoned carts',
                subtitle: 'Nudge customers on WhatsApp to finish checkout.',
              ),
              _sectionBody<AbandonedCart>(
                items: _carts,
                error: _cartsError,
                onRetry: _loadCarts,
                emptyIcon: PhosphorIconsFill.shoppingCart,
                emptyTitle: 'No abandoned carts',
                emptySubtitle: 'Carts left at checkout will appear here.',
                rowBuilder: _cartRow,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s200),
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(
                title: 'Loyalty & referral',
                subtitle: 'Points, referral codes and total spent.',
              ),
              _sectionBody<Customer>(
                items: _loyalty,
                error: _loyaltyError,
                onRetry: _loadLoyalty,
                emptyIcon: PhosphorIconsFill.star,
                emptyTitle: 'No loyalty customers yet',
                emptySubtitle:
                    'Customers with points or a referral code will appear here.',
                rowBuilder: _loyaltyRow,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s200),
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(
                title: 'Recently viewed',
                subtitle: 'What customers looked at most recently.',
              ),
              _sectionBody<RecentlyViewed>(
                items: _viewed,
                error: _viewedError,
                onRetry: _loadViewed,
                emptyIcon: PhosphorIconsFill.eye,
                emptyTitle: 'Nothing viewed recently',
                emptySubtitle:
                    'Products customers view will appear here.',
                rowBuilder: _viewedRow,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Shared loading / error / empty / list handling for one section.
  Widget _sectionBody<E>({
    required List<E>? items,
    required String? error,
    required VoidCallback onRetry,
    required IconData emptyIcon,
    required String emptyTitle,
    required String emptySubtitle,
    required Widget Function(E item) rowBuilder,
  }) {
    if (items == null && error == null) return const LoadingView();
    if (error != null) return ErrorView(message: error, onRetry: onRetry);
    final list = items!;
    if (list.isEmpty) {
      return EmptyState(
        icon: emptyIcon,
        title: emptyTitle,
        subtitle: emptySubtitle,
      );
    }
    return Column(
      children: [
        for (var i = 0; i < list.length; i++) ...[
          if (i > 0) const Divider(height: 1),
          rowBuilder(list[i]),
        ],
      ],
    );
  }

  Widget _alertRow(StockAlert alert) {
    final contact = alert.customerName.isNotEmpty
        ? alert.customerName
        : (alert.phone.isEmpty ? 'No contact' : alert.phone);
    final detail = alert.customerName.isNotEmpty && alert.phone.isNotEmpty
        ? alert.phone
        : '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s100),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: AppIcons.tile,
            height: AppIcons.tile,
            decoration: BoxDecoration(
              color: AppColors.warnSoft,
              borderRadius: BorderRadius.circular(AppRadii.tile),
            ),
            child: const Icon(
              PhosphorIconsFill.package,
              size: AppIcons.size,
              color: AppColors.warn,
            ),
          ),
          const SizedBox(width: AppSpacing.s100),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(alert.productName, style: AppText.cardTitle),
                const SizedBox(height: 2),
                Text(
                  'Stock: ${alert.productStock} · $contact'
                  '${detail.isEmpty ? '' : ' · $detail'}',
                  style: AppText.bodySecondary,
                ),
              ],
            ),
          ),
          if (alert.notified)
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  PhosphorIconsFill.checkCircle,
                  size: 20,
                  color: AppColors.good,
                ),
                SizedBox(width: 4),
                Text('Notified', style: AppText.bodySecondary),
              ],
            )
          else
            OutlinedButton(
              onPressed: () => _markAlertNotified(alert),
              child: const Text('Mark notified'),
            ),
        ],
      ),
    );
  }

  Widget _cartRow(AbandonedCart cart) {
    final name = cart.customerName.isNotEmpty
        ? cart.customerName
        : (cart.phone.isEmpty ? 'Customer' : cart.phone);
    final itemCount = cart.items.length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s100),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: AppIcons.tile,
            height: AppIcons.tile,
            decoration: BoxDecoration(
              color: AppColors.accentSoft,
              borderRadius: BorderRadius.circular(AppRadii.tile),
            ),
            child: const Icon(
              PhosphorIconsFill.shoppingCart,
              size: AppIcons.size,
              color: AppColors.accent,
            ),
          ),
          const SizedBox(width: AppSpacing.s100),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: AppText.cardTitle),
                const SizedBox(height: 2),
                Text(
                  '$itemCount item${itemCount == 1 ? '' : 's'} · '
                  '${formatTaka(cart.total)} · ${_lastActiveLabel(cart)}',
                  style: AppText.bodySecondary,
                ),
                if (cart.phone.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(cart.phone, style: AppText.caption),
                ],
              ],
            ),
          ),
          if (cart.reminded)
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  PhosphorIconsFill.checkCircle,
                  size: 20,
                  color: AppColors.good,
                ),
                SizedBox(width: 4),
                Text('Reminded', style: AppText.bodySecondary),
              ],
            )
          else
            FilledButton.icon(
              onPressed: () => _remindCart(cart),
              icon: const Icon(PhosphorIconsFill.whatsappLogo, size: 20),
              label: const Text('WhatsApp'),
            ),
        ],
      ),
    );
  }

  Widget _loyaltyRow(Customer customer) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s100),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: AppIcons.tile,
            height: AppIcons.tile,
            decoration: BoxDecoration(
              color: AppColors.accentSoft,
              borderRadius: BorderRadius.circular(AppRadii.tile),
            ),
            child: const Icon(
              PhosphorIconsFill.star,
              size: AppIcons.size,
              color: AppColors.accent,
            ),
          ),
          const SizedBox(width: AppSpacing.s100),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  customer.name.isEmpty ? 'Customer' : customer.name,
                  style: AppText.cardTitle,
                ),
                const SizedBox(height: 2),
                Text(
                  customer.phone.isEmpty ? 'No phone' : customer.phone,
                  style: AppText.bodySecondary,
                ),
                if (customer.referralCode.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Referral: ${customer.referralCode}',
                    style: AppText.caption,
                  ),
                ],
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${customer.points} points', style: AppText.cardTitle),
              const SizedBox(height: 2),
              Text(formatTaka(customer.totalSpent), style: AppText.money),
            ],
          ),
        ],
      ),
    );
  }

  Widget _viewedRow(RecentlyViewed viewed) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s100),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _productThumb(viewed.productImage),
          const SizedBox(width: AppSpacing.s100),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(viewed.productName, style: AppText.cardTitle),
                const SizedBox(height: 2),
                Text(
                  viewed.viewerName.isEmpty
                      ? timeAgo(viewed.viewedAt)
                      : '${viewed.viewerName} · ${timeAgo(viewed.viewedAt)}',
                  style: AppText.bodySecondary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _productThumb(String image) {
    const size = 48.0;
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.raised,
        borderRadius: BorderRadius.circular(AppRadii.tile),
      ),
      child: const Icon(
        PhosphorIconsFill.package,
        size: AppIcons.size,
        color: AppColors.secondary,
      ),
    );
    if (!image.startsWith('http')) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.tile),
      child: Image.network(
        image,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}
