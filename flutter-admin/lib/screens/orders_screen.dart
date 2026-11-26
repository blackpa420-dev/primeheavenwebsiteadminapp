// Prime Heaven Admin — Orders.
//
// List with search (number / phone / customer name) + 7-status filter,
// detail view with items, customer info, payment state (incl. TrxID),
// status changes, courier + tracking number, internal note, refund
// state, and the invoice (view + PNG export).
// The admin never creates or deletes orders — they come from the website.

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../models.dart';
import '../services/admin_api.dart';
import '../supabase_client.dart';
import '../theme.dart';
import '../widgets/common.dart';

const List<String> orderStatuses = [
  'pending',
  'confirmed',
  'processing',
  'shipped',
  'delivered',
  'cancelled',
  'returned',
];

/// Courier values are lowercase in the DB (CHECK constraint):
/// 'pathao' / 'steadfast'. Labels are display-only.
const Map<String, String> couriers = {
  'pathao': 'Pathao',
  'steadfast': 'Steadfast',
};

class OrdersScreen extends StatefulWidget {
  final int? openOrderId;
  final VoidCallback? onOrderOpened;
  const OrdersScreen({super.key, this.openOrderId, this.onOrderOpened});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<Order> _orders = [];
  bool _loading = true;
  String? _error;
  String _search = '';
  String? _statusFilter;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final orders = await AdminApi.listOrders(
        search: _search,
        status: _statusFilter,
      );
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _loading = false;
      });
      if (widget.openOrderId != null) {
        final target = _orders
            .where((o) => o.id == widget.openOrderId)
            .toList();
        if (target.isNotEmpty) {
          widget.onOrderOpened?.call();
          _openDetail(target.first);
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is SupabaseException ? e.message : e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _openDetail(Order order) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => OrderDetailPage(order: order),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: SearchField(
                controller: _searchController,
                hint: 'Search by order no., phone or name',
                onChanged: (v) {
                  _search = v;
                  _load();
                },
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            DropdownButton<String?>(
              value: _statusFilter,
              hint: const Text('All statuses'),
              items: [
                const DropdownMenuItem<String?>(
                    value: null, child: Text('All statuses')),
                for (final s in orderStatuses)
                  DropdownMenuItem<String?>(
                    value: s,
                    child: Text(
                        '${s[0].toUpperCase()}${s.substring(1)}'),
                  ),
              ],
              onChanged: (v) {
                _statusFilter = v;
                _load();
              },
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (_loading)
          const LoadingView()
        else if (_error != null)
          ErrorView(message: _error!, onRetry: _load)
        else if (_orders.isEmpty)
          const EmptyState(
            icon: PhosphorIconsFill.receipt,
            title: 'No orders yet',
            subtitle:
                'Orders placed on primeheaven.site will appear here.',
          )
        else
          AdminCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < _orders.length; i++) ...[
                  _OrderRow(
                    order: _orders[i],
                    onTap: () => _openDetail(_orders[i]),
                  ),
                  if (i < _orders.length - 1)
                    const Divider(height: 1),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _OrderRow extends StatelessWidget {
  final Order order;
  final VoidCallback onTap;
  const _OrderRow({required this.order, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
      leading: Container(
        width: AppSpacing.iconTile,
        height: AppSpacing.iconTile,
        decoration: BoxDecoration(
          color: AppColors.accentSoft,
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
        child: const Icon(
          PhosphorIconsFill.receipt,
          size: AppSpacing.iconSize,
          color: AppColors.accent,
        ),
      ),
      title: Text(order.number, style: AppTextStyles.bodyBold),
      subtitle: Text(
        '${order.customerName} · ${order.phone} · ${order.createdAt != null ? timeAgo(order.createdAt!) : ''}',
        style: AppTextStyles.bodySmall,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(formatTaka(order.total), style: AppTextStyles.bodyBold),
          const SizedBox(width: AppSpacing.sm),
          StatusChip(order.status),
        ],
      ),
      onTap: onTap,
    );
  }
}

// ---------------------------------------------------------------------------
// Order detail
// ---------------------------------------------------------------------------

class OrderDetailPage extends StatefulWidget {
  final Order order;
  const OrderDetailPage({super.key, required this.order});

  @override
  State<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends State<OrderDetailPage> {
  late Order _order;
  Payment? _payment;
  bool _loading = true;
  String? _error;
  late String _status;
  late final TextEditingController _courier;
  late final TextEditingController _tracking;
  late final TextEditingController _note;
  bool _savingStatus = false;
  bool _savingDelivery = false;
  bool _savingNote = false;
  bool _exportingPng = false;
  final _invoiceKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _order = widget.order;
    _status = _order.status;
    _courier = TextEditingController(text: _order.courier);
    _tracking = TextEditingController(text: _order.courierTrackingNo);
    _note = TextEditingController(text: _order.internalNote);
    _load();
  }

  @override
  void dispose() {
    _courier.dispose();
    _tracking.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        AdminApi.getOrder(_order.id),
        AdminApi.getOrderPayment(_order.id),
      ]);
      if (!mounted) return;
      setState(() {
        _order = results[0] as Order;
        _payment = results[1] as Payment?;
        _status = _order.status;
        _courier.text = _order.courier;
        _tracking.text = _order.courierTrackingNo;
        _note.text = _order.internalNote;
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

  Future<void> _changeStatus(String status) async {
    setState(() => _savingStatus = true);
    try {
      await AdminApi.updateOrderStatus(_order.id, status);
      if (!mounted) return;
      setState(() => _status = status);
      showSuccess(context, 'Order marked as $status');
      _load();
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    } finally {
      if (mounted) setState(() => _savingStatus = false);
    }
  }

  Future<void> _saveDelivery() async {
    if (_courier.text.trim().isEmpty) {
      showError(context, 'Choose a courier first');
      return;
    }
    setState(() => _savingDelivery = true);
    try {
      await AdminApi.updateOrderDelivery(
        _order.id,
        courier: _courier.text.trim(),
        trackingNo: _tracking.text.trim(),
      );
      if (!mounted) return;
      showSuccess(context, 'Delivery details saved');
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    } finally {
      if (mounted) setState(() => _savingDelivery = false);
    }
  }

  Future<void> _saveNote() async {
    setState(() => _savingNote = true);
    try {
      await AdminApi.saveOrderNote(_order.id, _note.text.trim());
      if (!mounted) return;
      showSuccess(context, 'Note saved');
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    } finally {
      if (mounted) setState(() => _savingNote = false);
    }
  }

  Future<void> _markRefundSent() async {
    final ok = await confirmDialog(
      context,
      title: 'Mark refund sent?',
      body:
          'This records that the refund for ${_order.number} has been sent to the customer.',
      confirmLabel: 'Mark refund sent',
      destructive: false,
    );
    if (!ok) return;
    try {
      await AdminApi.markRefundSent(_order.id);
      if (!mounted) return;
      showSuccess(context, 'Refund marked as sent');
      _load();
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    }
  }

  /// Captures the invoice as a 900x1240 PNG and tries to write it to the
  /// Downloads folder as PrimeHeaven-<order>-<phone>.png, then shows a
  /// preview. On Android 11+ scoped storage may refuse the direct write —
  /// the preview still lets the invoice be saved by screenshot.
  Future<void> _exportInvoicePng() async {
    setState(() => _exportingPng = true);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final boundary = _invoiceKey.currentContext
          ?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        throw const SupabaseException('Invoice is not on screen yet');
      }
      final image = await boundary.toImage(pixelRatio: 2);
      final byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = byteData?.buffer.asUint8List();
      if (bytes == null) {
        throw const SupabaseException('Could not render the invoice');
      }
      final fileName = 'PrimeHeaven-${_order.number}-${_order.phone}.png';
      var saved = false;
      try {
        final file = File('/storage/emulated/0/Download/$fileName');
        await file.writeAsBytes(bytes);
        saved = await file.exists();
      } catch (_) {
        saved = false;
      }
      if (!mounted) return;
      if (saved) {
        showSuccess(context, 'Invoice PNG saved to Downloads');
      } else {
        showSuccess(context,
            'Invoice ready — use the preview to save it (screenshot)');
      }
      await showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(fileName, style: AppTextStyles.bodyBold),
                const SizedBox(height: AppSpacing.sm),
                Image.memory(bytes),
                const SizedBox(height: AppSpacing.sm),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    } finally {
      if (mounted) setState(() => _exportingPng = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_order.number,
            style: AppTextStyles.pageTitle.copyWith(fontSize: 20)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.page),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: _loading
                ? const LoadingView()
                : _error != null
                    ? ErrorView(message: _error!, onRetry: _load)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildSummaryCard(),
                          const SizedBox(height: AppSpacing.lg),
                          _buildItemsCard(),
                          const SizedBox(height: AppSpacing.lg),
                          _buildStatusCard(),
                          const SizedBox(height: AppSpacing.lg),
                          _buildDeliveryCard(),
                          const SizedBox(height: AppSpacing.lg),
                          _buildPaymentCard(),
                          const SizedBox(height: AppSpacing.lg),
                          _buildNoteCard(),
                          const SizedBox(height: AppSpacing.lg),
                          _buildInvoiceCard(),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                      ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard() {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(_order.number,
                    style: AppTextStyles.sectionTitle),
              ),
              StatusChip(_order.status),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(_order.customerName, style: AppTextStyles.bodyBold),
          Text(_order.phone, style: AppTextStyles.body),
          if (_order.address.isNotEmpty)
            Text(_order.address, style: AppTextStyles.bodySmall),
          Text(
            [
              if (_order.area.isNotEmpty) _order.area,
              if (_order.zone.isNotEmpty) _order.zone,
            ].join(', '),
            style: AppTextStyles.bodySmall,
          ),
          if (_order.createdAt != null)
            Text('Placed ${timeAgo(_order.createdAt!)}',
                style: AppTextStyles.caption),
        ],
      ),
    );
  }

  Widget _buildItemsCard() {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(title: 'Items'),
          for (final item in _order.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.name,
                            style: AppTextStyles.bodyBold),
                        Text(
                          [
                            if (item.variant.isNotEmpty)
                              item.variant,
                            '× ${item.qty}',
                          ].join(' · '),
                          style: AppTextStyles.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Text(formatTaka(item.lineTotal),
                      style: AppTextStyles.bodyBold),
                ],
              ),
            ),
          const Divider(),
          _totalRow('Subtotal', _order.subtotal),
          _totalRow('Delivery', _order.deliveryCharge),
          if (_order.discount > 0)
            _totalRow('Discount', -_order.discount),
          const SizedBox(height: 4),
          _totalRow('Total payable', _order.total, bold: true),
        ],
      ),
    );
  }

  Widget _totalRow(String label, int value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: bold
                    ? AppTextStyles.bodyBold
                    : AppTextStyles.body),
          ),
          Text(
            value < 0 ? '- ${formatTaka(-value)}' : formatTaka(value),
            style: bold
                ? AppTextStyles.bodyBold
                : AppTextStyles.body,
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard() {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Order status',
            subtitle: 'Changing the status updates the website tracking',
          ),
          DropdownButtonFormField<String>(
            value: _status,
            items: [
              for (final s in orderStatuses)
                DropdownMenuItem(
                  value: s,
                  child: Text('${s[0].toUpperCase()}${s.substring(1)}'),
                ),
            ],
            onChanged: (v) {
              if (v != null && v != _status) _changeStatus(v);
            },
          ),
          if (_savingStatus)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(),
            ),
          if (_order.status == 'returned' ||
              _order.status == 'cancelled') ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Text(
                  'Refund: ${_order.refundStatus}',
                  style: AppTextStyles.body,
                ),
                const Spacer(),
                if (_order.refundStatus != 'refunded')
                  OutlinedButton(
                    onPressed: _markRefundSent,
                    child: const Text('Mark refund sent'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDeliveryCard() {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Delivery',
            subtitle: 'Courier and tracking number (manual tracking)',
          ),
          const FieldLabel('Courier'),
          DropdownButtonFormField<String>(
            value: _courier.text.isEmpty ? null : _courier.text,
            hint: const Text('Choose courier'),
            items: [
              for (final entry in couriers.entries)
                DropdownMenuItem(
                    value: entry.key, child: Text(entry.value)),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _courier.text = v);
            },
          ),
          const SizedBox(height: AppSpacing.md),
          const FieldLabel('Tracking number'),
          AppTextField(
            controller: _tracking,
            hint: 'Courier tracking number',
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: _savingDelivery ? null : _saveDelivery,
            child: const Text('Save delivery details'),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentCard() {
    final payment = _payment;
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(title: 'Payment'),
          Row(
            children: [
              Expanded(
                child: Text(
                  paymentMethodLabel(_order.paymentMethod),
                  style: AppTextStyles.bodyBold,
                ),
              ),
              if (payment != null) StatusChip(payment.status),
            ],
          ),
          const SizedBox(height: 4),
          Text('Amount: ${formatTaka(_order.total)}',
              style: AppTextStyles.body),
          if (payment != null && payment.trxId.isNotEmpty)
            Text('TrxID: ${payment.trxId}',
                style: AppTextStyles.body),
          if (_order.paymentMethod == 'cod')
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Cash on Delivery — marked paid only when the order is delivered.',
                style: AppTextStyles.bodySmall,
              ),
            ),
          if (payment != null &&
              payment.status == 'unpaid' &&
              _order.paymentMethod != 'cod')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Unpaid — verify the TrxID on the Payments screen.',
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.bad),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNoteCard() {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Internal note',
            subtitle: 'Only staff can see this note',
          ),
          AppTextField(
            controller: _note,
            maxLines: 3,
            hint: 'Note about this order…',
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: _savingNote ? null : _saveNote,
            child: const Text('Save note'),
          ),
        ],
      ),
    );
  }

  Widget _buildInvoiceCard() {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Invoice',
            subtitle:
                'Printable invoice — PNG is 900×1240, named PrimeHeaven-<order>-<phone>.png',
          ),
          RepaintBoundary(
            key: _invoiceKey,
            child: _InvoiceView(order: _order, payment: _payment),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: _exportingPng ? null : _exportInvoicePng,
            icon: const Icon(PhosphorIconsBold.downloadSimple, size: 18),
            label: const Text('Download invoice PNG'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Invoice layout (also the PNG capture source — 900×1240 at pixelRatio 2
// from a 450×620 logical box)
// ---------------------------------------------------------------------------

class _InvoiceView extends StatelessWidget {
  final Order order;
  final Payment? payment;
  const _InvoiceView({required this.order, this.payment});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 450,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.hairline),
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(
                    'assets/images/store-logo.webp',
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Prime Heaven',
                        style: AppTextStyles.brandWordmark
                            .copyWith(fontSize: 20)),
                    Text('PARTNER OF YOUR SWEET MOMENTS',
                        style: AppTextStyles.caption),
                  ],
                ),
              ),
              Text('INVOICE',
                  style: AppTextStyles.pageTitle.copyWith(fontSize: 18)),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 8),
          Text('Order: ${order.number}', style: AppTextStyles.bodyBold),
          Text(
            order.createdAt != null
                ? 'Date: ${order.createdAt!.day}/${order.createdAt!.month}/${order.createdAt!.year}'
                : '',
            style: AppTextStyles.bodySmall,
          ),
          const SizedBox(height: 12),
          Text('Billed to', style: AppTextStyles.label),
          Text(order.customerName, style: AppTextStyles.bodyBold),
          Text(order.phone, style: AppTextStyles.body),
          if (order.address.isNotEmpty)
            Text(order.address, style: AppTextStyles.bodySmall),
          const SizedBox(height: 12),
          const Divider(),
          for (final item in order.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${item.name} × ${item.qty}',
                      style: AppTextStyles.body,
                    ),
                  ),
                  Text(formatTaka(item.lineTotal),
                      style: AppTextStyles.body),
                ],
              ),
            ),
          const Divider(),
          _invoiceTotal('Subtotal', order.subtotal),
          _invoiceTotal('Delivery', order.deliveryCharge),
          if (order.discount > 0)
            _invoiceTotal('Discount', -order.discount),
          const SizedBox(height: 4),
          _invoiceTotal('Total payable', order.total, bold: true),
          const SizedBox(height: 12),
          Text(
            'Payment: ${paymentMethodLabel(order.paymentMethod)}${payment != null ? ' · ${payment!.status}' : ''}',
            style: AppTextStyles.bodySmall,
          ),
          if (payment != null && payment!.trxId.isNotEmpty)
            Text('TrxID: ${payment!.trxId}',
                style: AppTextStyles.bodySmall),
          const SizedBox(height: 16),
          Text(
            'Thank you for shopping with Prime Heaven!',
            style: AppTextStyles.bodySmall
                .copyWith(color: AppColors.secondary),
          ),
        ],
      ),
    );
  }

  Widget _invoiceTotal(String label, int value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style:
                    bold ? AppTextStyles.bodyBold : AppTextStyles.body),
          ),
          Text(
            value < 0 ? '- ${formatTaka(-value)}' : formatTaka(value),
            style: bold ? AppTextStyles.bodyBold : AppTextStyles.body,
          ),
        ],
      ),
    );
  }
}
