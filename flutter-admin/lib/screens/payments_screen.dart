// Prime Heaven Admin — Payments.
//
// Monthly summary (this calendar month only), the payment list with
// manual TrxID verification, totals by method, and a note that the
// bKash Payment Gateway and ZiniPay are not connected yet.
// Returns only page content; main.dart wraps this in AdminScaffold.
//
// Verification goes through AdminApi.verifyPayment (the verify_payment
// RPC). COD is never verifiable here: the RPC refuses COD, and the
// Verify button is only shown on unpaid non-COD rows.

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../models.dart';
import '../services/admin_api.dart';
import '../theme.dart';
import '../widgets/common.dart';

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  bool _loading = true;
  String? _error;
  List<Payment> _payments = [];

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
      final payments = await AdminApi.listPayments();
      if (!mounted) return;
      setState(() {
        _payments = payments;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  bool _isThisMonth(DateTime? dt) {
    if (dt == null) return false;
    final now = DateTime.now();
    return dt.year == now.year && dt.month == now.month;
  }

  String _methodOf(Payment payment) {
    if (payment.method.isNotEmpty) return payment.method;
    final fromOrder = payment.order['payment_method']?.toString() ?? '';
    return fromOrder.isEmpty ? 'cod' : fromOrder;
  }

  String _orderNumberOf(Payment payment) {
    final number = payment.order['number']?.toString() ?? '';
    return number.isEmpty ? 'Order #${payment.orderId}' : number;
  }

  String _customerOf(Payment payment) {
    final name = payment.order['customer_name']?.toString() ?? '';
    return name.isEmpty ? '—' : name;
  }

  Future<void> _showVerifyDialog(Payment payment) async {
    final trxController = TextEditingController(text: payment.trxId);
    final orderTotal =
        (payment.order['total'] as num?)?.toInt() ?? payment.amount;
    final amountController = TextEditingController(
      text: (payment.amount > 0 ? payment.amount : orderTotal).toString(),
    );
    var verifying = false;

    final verified = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Verify payment', style: AppText.sectionTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${_orderNumberOf(payment)} · ${_customerOf(payment)}',
                  style: AppText.bodySecondary,
                ),
                const SizedBox(height: AppSpacing.s100),
                Text(
                  'Order total: ${formatTaka(orderTotal)}',
                  style: AppText.body,
                ),
                const SizedBox(height: AppSpacing.s200),
                const FieldLabel('TrxID', required: true),
                AppTextField(
                  controller: trxController,
                  hint: 'e.g. 9HX7K2M4P1',
                ),
                const SizedBox(height: AppSpacing.s100),
                const FieldLabel('Amount (৳)', required: true),
                AppTextField(
                  controller: amountController,
                  hint: 'Must match the order total',
                  keyboardType: TextInputType.number,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: verifying
                  ? null
                  : () async {
                      final trxId = trxController.text.trim();
                      final amount =
                          int.tryParse(amountController.text.trim());
                      if (trxId.isEmpty) {
                        showError(ctx, 'Enter the TrxID from the payment.');
                        return;
                      }
                      if (amount == null || amount <= 0) {
                        showError(ctx, 'Enter a valid amount.');
                        return;
                      }
                      setDialogState(() => verifying = true);
                      try {
                        final result = await AdminApi.verifyPayment(
                          payment.orderId,
                          trxId,
                          amount,
                        );
                        final status =
                            result['status']?.toString().toLowerCase();
                        final ok = result['ok'] == true ||
                            result['success'] == true ||
                            status == 'paid' ||
                            status == 'verified' ||
                            status == 'success';
                        if (ok) {
                          if (ctx.mounted) Navigator.of(ctx).pop(true);
                        } else {
                          // Surface the RPC's own message (amount
                          // mismatch, TrxID already used, already paid…).
                          final message = result['message']?.toString() ??
                              result['error']?.toString() ??
                              result['detail']?.toString() ??
                              'Verification failed.';
                          setDialogState(() => verifying = false);
                          if (ctx.mounted) showError(ctx, message);
                        }
                      } catch (e) {
                        // The RPC raises on refusal too; show its message.
                        setDialogState(() => verifying = false);
                        if (ctx.mounted) showError(ctx, e);
                      }
                    },
              child: Text(verifying ? 'Verifying…' : 'Verify payment'),
            ),
          ],
        ),
      ),
    );
    if (verified == true && mounted) {
      showSuccess(context, 'Payment verified.');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView();
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);

    final now = DateTime.now();
    final thisMonth =
        _payments.where((p) => _isThisMonth(p.createdAt)).toList();
    final received = thisMonth
        .where((p) => p.status == 'paid')
        .fold<int>(0, (sum, p) => sum + p.amount);
    final unpaid = thisMonth
        .where((p) => p.status != 'paid')
        .fold<int>(0, (sum, p) => sum + p.amount);

    // Totals per method, from the same list.
    final byMethod = <String, (int paid, int unpaid, int count)>{};
    for (final p in _payments) {
      final method = _methodOf(p);
      final cur = byMethod[method] ?? (0, 0, 0);
      byMethod[method] = (
        cur.$1 + (p.status == 'paid' ? p.amount : 0),
        cur.$2 + (p.status == 'paid' ? 0 : p.amount),
        cur.$3 + 1,
      );
    }
    final methodEntries = byMethod.entries.toList()
      ..sort((a, b) => (b.value.$1 + b.value.$2).compareTo(a.value.$1 + a.value.$2));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Received this month',
                value: formatTaka(received),
                delta:
                    '${thisMonth.where((p) => p.status == 'paid').length} payments · ${now.month}/${now.year}',
                icon: PhosphorIconsFill.wallet,
              ),
            ),
            const SizedBox(width: AppSpacing.s100),
            Expanded(
              child: StatCard(
                label: 'Unpaid this month',
                value: formatTaka(unpaid),
                delta:
                    '${thisMonth.where((p) => p.status != 'paid').length} payments waiting',
                icon: PhosphorIconsFill.clock,
                iconColor: AppColors.warn,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s300),
        const SectionHeader(
          title: 'Payments',
          subtitle: 'Newest first. Verify a TrxID to mark a payment paid.',
        ),
        if (_payments.isEmpty)
          const EmptyState(
            icon: PhosphorIconsFill.wallet,
            title: 'No payments yet',
            subtitle: 'Payments appear here when an order is placed.',
          )
        else
          ..._payments.map(_paymentRow),
        const SizedBox(height: AppSpacing.s300),
        const SectionHeader(title: 'By method'),
        if (_payments.isEmpty)
          const EmptyState(
            icon: PhosphorIconsFill.chartPieSlice,
            title: 'Nothing to total yet',
            subtitle: 'Method totals appear once there are payments.',
          )
        else
          AdminCard(
            child: Column(
              children: [
                for (var i = 0; i < methodEntries.length; i++) ...[
                  if (i > 0) const Divider(height: AppSpacing.s200),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              paymentMethodLabel(methodEntries[i].key),
                              style: AppText.cardTitle,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${methodEntries[i].value.$3} payment${methodEntries[i].value.$3 == 1 ? '' : 's'}',
                              style: AppText.caption,
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'Paid ${formatTaka(methodEntries[i].value.$1)}',
                            style: AppText.body,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Unpaid ${formatTaka(methodEntries[i].value.$2)}',
                            style: AppText.bodySecondary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.s300),
        AdminCard(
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
                  PhosphorIconsFill.warningCircle,
                  size: AppIcons.size,
                  color: AppColors.warn,
                ),
              ),
              const SizedBox(width: AppSpacing.s100),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Not connected yet', style: AppText.cardTitle),
                    SizedBox(height: 4),
                    Text(
                      'bKash Payment Gateway and ZiniPay are not connected yet. '
                      'Payments above are verified manually with the TrxID.',
                      style: AppText.bodySecondary,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _paymentRow(Payment payment) {
    final method = _methodOf(payment);
    final isPaid = payment.status == 'paid';
    final canVerify = !isPaid && method != 'cod';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s100),
      child: AdminCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(_orderNumberOf(payment), style: AppText.cardTitle),
                ),
                StatusChip(payment.status),
              ],
            ),
            const SizedBox(height: 4),
            Text(_customerOf(payment), style: AppText.bodySecondary),
            const SizedBox(height: AppSpacing.s100),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(paymentMethodLabel(method), style: AppText.body),
                      const SizedBox(height: 2),
                      Text(
                        payment.trxId.isEmpty
                            ? 'No TrxID'
                            : 'TrxID ${payment.trxId}',
                        style: AppText.caption,
                      ),
                      const SizedBox(height: 2),
                      Text(timeAgo(payment.createdAt), style: AppText.caption),
                    ],
                  ),
                ),
                Text(formatTaka(payment.amount), style: AppText.money),
              ],
            ),
            if (canVerify) ...[
              const SizedBox(height: AppSpacing.s100),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: () => _showVerifyDialog(payment),
                  icon: const Icon(PhosphorIconsBold.check, size: 18),
                  label: const Text('Verify'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
