// Prime Heaven Admin — Expenses & Returns.
//
// Profit summary (delivered-order revenue minus total expenses, labelled
// "Before product cost"), the expenses list with add/delete, and the
// returns section with "Mark refund sent".
// Returns only page content; main.dart wraps this in AdminScaffold.
//
// NOTE: AdminApi.saveExpense only inserts (there is no update-expense
// method), so expenses can be added and deleted but not edited.
// NOTE: the Expense model has no note column, so a note entered in the
// add form is kept as part of the expense label, e.g. "Rent (July)".

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../models.dart';
import '../services/admin_api.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Form labels -> stored category values (see Expense in models.dart).
const Map<String, String> _expenseCategories = {
  'Rent': 'rent',
  'Delivery': 'courier',
  'Packaging': 'packaging',
  'Marketing': 'ads',
  'Other': 'other',
};

String _categoryLabel(String stored) {
  for (final entry in _expenseCategories.entries) {
    if (entry.value == stored) return entry.key;
  }
  return stored.isEmpty ? 'Other' : stored;
}

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  bool _loading = true;
  String? _error;
  List<Order> _orders = [];
  List<Expense> _expenses = [];
  List<Order> _returns = [];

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
      final results = await Future.wait([
        AdminApi.listOrders(),
        AdminApi.listExpenses(),
        AdminApi.listReturns(),
      ]);
      if (!mounted) return;
      setState(() {
        _orders = results[0] as List<Order>;
        _expenses = results[1] as List<Expense>;
        _returns = results[2] as List<Order>;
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

  Future<void> _showAddDialog() async {
    final titleController = TextEditingController();
    final amountController = TextEditingController();
    final dateController = TextEditingController(
      text: _todayIso(),
    );
    final noteController = TextEditingController();
    var category = 'Other';
    var saving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add expense', style: AppText.sectionTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const FieldLabel('Title', required: true),
                AppTextField(
                  controller: titleController,
                  hint: 'e.g. Shop rent',
                ),
                const SizedBox(height: AppSpacing.s100),
                const FieldLabel('Amount (৳)', required: true),
                AppTextField(
                  controller: amountController,
                  hint: 'e.g. 5000',
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: AppSpacing.s100),
                const FieldLabel('Category'),
                DropdownButtonFormField<String>(
                  value: category,
                  decoration: const InputDecoration(),
                  items: _expenseCategories.keys
                      .map((label) => DropdownMenuItem(
                            value: label,
                            child: Text(label),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => category = v);
                  },
                ),
                const SizedBox(height: AppSpacing.s100),
                const FieldLabel('Date', required: true),
                AppTextField(
                  controller: dateController,
                  hint: 'YYYY-MM-DD',
                  keyboardType: TextInputType.datetime,
                ),
                const SizedBox(height: AppSpacing.s100),
                const FieldLabel('Note'),
                AppTextField(
                  controller: noteController,
                  hint: 'Optional note',
                  maxLines: 2,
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
              onPressed: saving
                  ? null
                  : () async {
                      final title = titleController.text.trim();
                      final amount =
                          int.tryParse(amountController.text.trim());
                      final date = dateController.text.trim();
                      if (title.isEmpty) {
                        showError(ctx, 'Enter a title.');
                        return;
                      }
                      if (amount == null || amount <= 0) {
                        showError(ctx, 'Enter an amount above 0.');
                        return;
                      }
                      if (date.isEmpty) {
                        showError(ctx, 'Enter a date.');
                        return;
                      }
                      setDialogState(() => saving = true);
                      try {
                        final note = noteController.text.trim();
                        await AdminApi.saveExpense(Expense(
                          label: note.isEmpty ? title : '$title ($note)',
                          category: _expenseCategories[category] ?? 'other',
                          amount: amount,
                          date: date,
                        ));
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      } catch (e) {
                        setDialogState(() => saving = false);
                        if (ctx.mounted) showError(ctx, e);
                      }
                    },
              child: Text(saving ? 'Saving…' : 'Save expense'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      showSuccess(context, 'Expense added.');
      _load();
    }
  }

  Future<void> _deleteExpense(Expense expense) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete expense?',
      body: '“${expense.label}” (${formatTaka(expense.amount)}) will be removed.',
    );
    if (!ok) return;
    try {
      await AdminApi.deleteExpense(expense.id!);
      if (mounted) {
        showSuccess(context, 'Expense deleted.');
        _load();
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _markRefundSent(Order order) async {
    final ok = await confirmDialog(
      context,
      title: 'Mark refund sent?',
      body:
          'Order ${order.number} will be marked as refunded. Only do this after the money has actually been sent back.',
      confirmLabel: 'Mark refund sent',
      destructive: false,
    );
    if (!ok) return;
    try {
      await AdminApi.markRefundSent(order.id);
      if (mounted) {
        showSuccess(context, 'Refund marked as sent.');
        _load();
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  String _todayIso() {
    final now = DateTime.now();
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');
    return '${now.year}-$month-$day';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView();
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);

    final deliveredRevenue = _orders
        .where((o) => o.status == 'delivered')
        .fold<int>(0, (sum, o) => sum + o.total);
    final totalExpenses =
        _expenses.fold<int>(0, (sum, e) => sum + e.amount);
    final profit = deliveredRevenue - totalExpenses;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Profit', style: AppText.sectionTitle),
              const SizedBox(height: 4),
              const Text(
                'Before product cost',
                style: AppText.bodySecondary,
              ),
              const SizedBox(height: AppSpacing.s200),
              Text(
                formatTaka(profit),
                style: AppText.moneyLarge.copyWith(
                  color: profit < 0 ? AppColors.bad : AppColors.good,
                ),
              ),
              const SizedBox(height: AppSpacing.s200),
              Row(
                children: [
                  Expanded(
                    child: _summaryCell(
                      'Delivered revenue',
                      formatTaka(deliveredRevenue),
                      PhosphorIconsFill.truck,
                    ),
                  ),
                  Expanded(
                    child: _summaryCell(
                      'Total expenses',
                      formatTaka(totalExpenses),
                      PhosphorIconsFill.wallet,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s300),
        SectionHeader(
          title: 'Expenses',
          subtitle: 'Money spent running the shop.',
          trailing: FilledButton.icon(
            onPressed: _showAddDialog,
            icon: const Icon(PhosphorIconsBold.plus, size: 18),
            label: const Text('Add expense'),
          ),
        ),
        if (_expenses.isEmpty)
          const EmptyState(
            icon: PhosphorIconsFill.wallet,
            title: 'No expenses yet',
            subtitle: 'Add rent, delivery, packaging or marketing costs here.',
          )
        else
          ..._expenses.map(_expenseRow),
        const SizedBox(height: AppSpacing.s400),
        const SectionHeader(
          title: 'Returns',
          subtitle: 'Returned and cancelled orders, and their refunds.',
        ),
        if (_returns.isEmpty)
          const EmptyState(
            icon: PhosphorIconsFill.arrowCounterClockwise,
            title: 'No returns yet',
            subtitle: 'Returned and cancelled orders will show here.',
          )
        else
          ..._returns.map(_returnRow),
      ],
    );
  }

  Widget _summaryCell(String label, String value, IconData icon) {
    return Row(
      children: [
        Container(
          width: AppIcons.tile,
          height: AppIcons.tile,
          decoration: BoxDecoration(
            color: AppColors.accentSoft,
            borderRadius: BorderRadius.circular(AppRadii.tile),
          ),
          child: Icon(icon, size: AppIcons.size, color: AppColors.accent),
        ),
        const SizedBox(width: AppSpacing.s100),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppText.bodySecondary),
              const SizedBox(height: 2),
              Text(value, style: AppText.money),
            ],
          ),
        ),
      ],
    );
  }

  Widget _expenseRow(Expense expense) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s100),
      child: AdminCard(
        child: Row(
          children: [
            Container(
              width: AppIcons.tile,
              height: AppIcons.tile,
              decoration: BoxDecoration(
                color: AppColors.accentSoft,
                borderRadius: BorderRadius.circular(AppRadii.tile),
              ),
              child: const Icon(
                PhosphorIconsFill.receipt,
                size: AppIcons.size,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(width: AppSpacing.s100),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(expense.label, style: AppText.cardTitle),
                  const SizedBox(height: 2),
                  Text(
                    '${_categoryLabel(expense.category)} · ${expense.date}',
                    style: AppText.bodySecondary,
                  ),
                ],
              ),
            ),
            Text(formatTaka(expense.amount), style: AppText.money),
            IconButton(
              tooltip: 'Delete expense',
              onPressed: () => _deleteExpense(expense),
              icon: const Icon(
                PhosphorIconsBold.trash,
                size: 18,
                color: AppColors.bad,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _returnRow(Order order) {
    final refunded = order.refundStatus == 'refunded';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s100),
      child: AdminCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(order.number, style: AppText.cardTitle),
                ),
                StatusChip(order.status),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${order.customerName} · ${order.phone}',
              style: AppText.bodySecondary,
            ),
            const SizedBox(height: AppSpacing.s100),
            Row(
              children: [
                Expanded(
                  child: Text(
                    refunded
                        ? 'Refund sent'
                        : order.refundStatus == 'pending'
                            ? 'Refund pending'
                            : 'No refund yet',
                    style: AppText.body,
                  ),
                ),
                Text(formatTaka(order.total), style: AppText.money),
              ],
            ),
            if (!refunded) ...[
              const SizedBox(height: AppSpacing.s100),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: () => _markRefundSent(order),
                  icon: const Icon(PhosphorIconsBold.check, size: 18),
                  label: const Text('Mark refund sent'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
