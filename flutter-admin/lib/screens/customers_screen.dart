// Prime Heaven Admin — Customers.
//
// List + detail + add. No demo data: the database starts empty and the
// empty state says so. Returns only page content; main.dart wraps this
// screen in AdminScaffold.
//
// NOTE: the Customer model has no email column (see models.dart), so the
// detail view shows phone / address / area instead of an email address.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../models.dart';
import '../services/admin_api.dart';
import '../theme.dart';
import '../widgets/common.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  bool _loading = true;
  String? _error;
  List<Customer> _customers = [];

  CustomerDetail? _detail;
  bool _detailLoading = false;
  String? _detailError;
  int? _detailId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final customers = await AdminApi.listCustomers(
        search: _searchController.text,
      );
      if (!mounted) return;
      setState(() {
        _customers = customers;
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

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _load);
  }

  Future<void> _openDetail(Customer customer) async {
    setState(() {
      _detailId = customer.id;
      _detailLoading = true;
      _detailError = null;
      _detail = null;
    });
    try {
      final detail = await AdminApi.getCustomer(customer.id);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _detailLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _detailError = e.toString();
        _detailLoading = false;
      });
    }
  }

  void _closeDetail() {
    setState(() {
      _detail = null;
      _detailError = null;
      _detailId = null;
    });
  }

  Future<void> _showAddDialog() async {
    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    final addressController = TextEditingController();
    final areaController = TextEditingController();
    var saving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add customer', style: AppText.sectionTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const FieldLabel('Name', required: true),
                AppTextField(controller: nameController, hint: 'Customer name'),
                const SizedBox(height: AppSpacing.s100),
                const FieldLabel('Phone'),
                AppTextField(
                  controller: phoneController,
                  hint: '01XXXXXXXXX',
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: AppSpacing.s100),
                const FieldLabel('Address'),
                AppTextField(
                  controller: addressController,
                  hint: 'House, street, area',
                  maxLines: 2,
                ),
                const SizedBox(height: AppSpacing.s100),
                const FieldLabel('Area'),
                AppTextField(controller: areaController, hint: 'e.g. Mymensingh Sadar'),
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
                      if (nameController.text.trim().isEmpty) {
                        showError(ctx, 'Name is required.');
                        return;
                      }
                      setDialogState(() => saving = true);
                      try {
                        await AdminApi.addCustomer(Customer(
                          id: 0,
                          name: nameController.text.trim(),
                          phone: phoneController.text.trim(),
                          address: addressController.text.trim(),
                          area: areaController.text.trim(),
                        ));
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      } catch (e) {
                        setDialogState(() => saving = false);
                        if (ctx.mounted) showError(ctx, e);
                      }
                    },
              child: Text(saving ? 'Saving…' : 'Save customer'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      showSuccess(context, 'Customer added.');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_detailLoading) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _backButton(),
          const LoadingView(),
        ],
      );
    }
    if (_detailError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _backButton(),
          ErrorView(
            message: _detailError!,
            onRetry: () {
              final id = _detailId;
              if (id != null) {
                _openDetail(Customer(id: id, name: '', phone: ''));
              } else {
                _closeDetail();
              }
            },
          ),
        ],
      );
    }
    if (_detail != null) return _buildDetail(_detail!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: SearchField(
                controller: _searchController,
                hint: 'Search by name or phone',
                onChanged: _onSearchChanged,
              ),
            ),
            const SizedBox(width: AppSpacing.s100),
            FilledButton.icon(
              onPressed: _showAddDialog,
              icon: const Icon(PhosphorIconsBold.plus, size: 18),
              label: const Text('Add customer'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s200),
        if (_loading)
          const LoadingView()
        else if (_error != null)
          ErrorView(message: _error!, onRetry: _load)
        else if (_customers.isEmpty)
          const EmptyState(
            icon: PhosphorIconsFill.users,
            title: 'No customers yet',
            subtitle: 'Customers appear here when someone places an order.',
          )
        else
          ..._customers.map(_customerRow),
      ],
    );
  }

  Widget _backButton() {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: _closeDetail,
        icon: const Icon(PhosphorIconsBold.arrowLeft, size: 18),
        label: const Text('All customers'),
      ),
    );
  }

  Widget _customerRow(Customer customer) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s100),
      child: AdminCard(
        child: InkWell(
          onTap: () => _openDetail(customer),
          borderRadius: BorderRadius.circular(AppRadii.card),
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
                  PhosphorIconsFill.user,
                  size: AppIcons.size,
                  color: AppColors.accent,
                ),
              ),
              const SizedBox(width: AppSpacing.s100),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(customer.name, style: AppText.cardTitle),
                    const SizedBox(height: 2),
                    Text(
                      customer.phone.isEmpty ? 'No phone' : customer.phone,
                      style: AppText.bodySecondary,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(formatTaka(customer.totalSpent), style: AppText.money),
                  const SizedBox(height: 2),
                  Text(
                    '${customer.orderCount} order${customer.orderCount == 1 ? '' : 's'}',
                    style: AppText.caption,
                  ),
                ],
              ),
              const SizedBox(width: AppSpacing.s75),
              const Icon(
                PhosphorIconsBold.caretRight,
                size: 18,
                color: AppColors.faint,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetail(CustomerDetail detail) {
    final customer = detail.customer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _backButton(),
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: AppIcons.tile,
                    height: AppIcons.tile,
                    decoration: BoxDecoration(
                      color: AppColors.accentSoft,
                      borderRadius:
                          BorderRadius.circular(AppRadii.tile),
                    ),
                    child: const Icon(
                      PhosphorIconsFill.user,
                      size: AppIcons.size,
                      color: AppColors.accent,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s100),
                  Expanded(
                    child: Text(customer.name, style: AppText.pageTitle),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s200),
              _detailRow('Phone', customer.phone.isEmpty ? '—' : customer.phone),
              _detailRow('Address', customer.address.isEmpty ? '—' : customer.address),
              if (customer.area.isNotEmpty) _detailRow('Area', customer.area),
              _detailRow('Zone', customer.zone),
              if (customer.referralCode.isNotEmpty)
                _detailRow('Referral code', customer.referralCode),
              if (customer.referredBy.isNotEmpty)
                _detailRow('Referred by', customer.referredBy),
              if (customer.createdAt != null)
                _detailRow('Customer since', timeAgo(customer.createdAt)),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s200),
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Total spent',
                value: formatTaka(customer.totalSpent),
                icon: PhosphorIconsFill.wallet,
              ),
            ),
            const SizedBox(width: AppSpacing.s100),
            Expanded(
              child: StatCard(
                label: 'Orders',
                value: '${customer.orderCount}',
                icon: PhosphorIconsFill.receipt,
              ),
            ),
            const SizedBox(width: AppSpacing.s100),
            Expanded(
              child: StatCard(
                label: 'Points',
                value: '${customer.points}',
                icon: PhosphorIconsFill.star,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s300),
        const SectionHeader(
          title: 'Order history',
          subtitle: 'Every order from this customer, newest first.',
        ),
        if (detail.orders.isEmpty)
          const EmptyState(
            icon: PhosphorIconsFill.receipt,
            title: 'No orders yet',
            subtitle: 'Orders from this customer will show here.',
          )
        else
          ...detail.orders.map((order) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s100),
                child: AdminCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(order.number, style: AppText.cardTitle),
                            const SizedBox(height: 2),
                            Text(
                              timeAgo(order.createdAt),
                              style: AppText.caption,
                            ),
                          ],
                        ),
                      ),
                      StatusChip(order.status),
                      const SizedBox(width: AppSpacing.s100),
                      Text(formatTaka(order.total), style: AppText.money),
                    ],
                  ),
                ),
              )),
      ],
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s75),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: AppText.bodySecondary),
          ),
          Expanded(child: Text(value, style: AppText.body)),
        ],
      ),
    );
  }
}
