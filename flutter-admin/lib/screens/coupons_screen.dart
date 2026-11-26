// Prime Heaven Admin — Coupons & Offers.
//
// One scroll, three sections: coupons, flash sales, bundles.
// No demo data: every list starts empty until the shop adds something.
// Returns only page content; main.dart wraps this in AdminScaffold.
//
// Flash sales: add/edit keeps it simple — name, dates, active toggle,
// plus one product at a time (product dropdown + sale price field) added
// to the sale being edited, with a remove button per item. Saving calls
// AdminApi.saveSale, which rewrites the sale's items.
//
// Bundles: discount is clamped to max 10% in the form (the DB CHECK
// caps it at 10 too).

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../models.dart';
import '../services/admin_api.dart';
import '../theme.dart';
import '../widgets/common.dart';

class CouponsScreen extends StatefulWidget {
  const CouponsScreen({super.key});

  @override
  State<CouponsScreen> createState() => _CouponsScreenState();
}

class _CouponsScreenState extends State<CouponsScreen> {
  bool _loading = true;
  String? _error;
  List<Coupon> _coupons = [];
  List<Sale> _sales = [];
  List<Bundle> _bundles = [];
  List<Product> _products = [];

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
        AdminApi.listCoupons(),
        AdminApi.listSales(),
        AdminApi.listBundles(),
        AdminApi.listProducts(),
      ]);
      if (!mounted) return;
      setState(() {
        _coupons = results[0] as List<Coupon>;
        _sales = results[1] as List<Sale>;
        _bundles = results[2] as List<Bundle>;
        _products = results[3] as List<Product>;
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

  String _productName(int id) {
    for (final p in _products) {
      if (p.id == id) return p.nameEn;
    }
    return 'Product $id';
  }

  // -------------------------------------------------------------------------
  // Coupons
  // -------------------------------------------------------------------------

  Future<void> _showCouponDialog([Coupon? existing]) async {
    final codeController =
        TextEditingController(text: existing?.code ?? '');
    final valueController =
        TextEditingController(text: existing == null ? '' : '${existing.value}');
    final minOrderController = TextEditingController(
        text: existing == null ? '' : '${existing.minOrder}');
    final limitController = TextEditingController(
        text: existing == null ? '' : '${existing.usageLimit}');
    var type = existing?.type ?? 'pct';
    var active = existing?.active ?? true;
    var saving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            existing == null ? 'Add coupon' : 'Edit coupon',
            style: AppText.sectionTitle,
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const FieldLabel('Code', required: true),
                AppTextField(controller: codeController, hint: 'e.g. PRIME10'),
                const SizedBox(height: AppSpacing.s100),
                const FieldLabel('Type'),
                DropdownButtonFormField<String>(
                  value: type,
                  decoration: const InputDecoration(),
                  items: const [
                    DropdownMenuItem(value: 'pct', child: Text('Percent off')),
                    DropdownMenuItem(value: 'fixed', child: Text('Fixed amount off')),
                    DropdownMenuItem(value: 'ship', child: Text('Free delivery')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => type = v);
                  },
                ),
                const SizedBox(height: AppSpacing.s100),
                const FieldLabel('Value', required: true),
                AppTextField(
                  controller: valueController,
                  hint: type == 'pct' ? 'Percent, e.g. 10' : 'Amount in ৳',
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: AppSpacing.s100),
                const FieldLabel('Minimum order (৳)'),
                AppTextField(
                  controller: minOrderController,
                  hint: '0 for no minimum',
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: AppSpacing.s100),
                const FieldLabel('Usage limit'),
                AppTextField(
                  controller: limitController,
                  hint: '0 for unlimited',
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: AppSpacing.s100),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active', style: AppText.body),
                  value: active,
                  onChanged: (v) => setDialogState(() => active = v),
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
                      final code = codeController.text.trim();
                      final value = int.tryParse(valueController.text.trim());
                      if (code.isEmpty) {
                        showError(ctx, 'Enter a coupon code.');
                        return;
                      }
                      if (value == null || value <= 0) {
                        showError(ctx, 'Enter a value above 0.');
                        return;
                      }
                      setDialogState(() => saving = true);
                      try {
                        await AdminApi.saveCoupon(Coupon(
                          id: existing?.id,
                          code: code,
                          type: type,
                          value: value,
                          minOrder: int.tryParse(minOrderController.text.trim()) ?? 0,
                          usageLimit: int.tryParse(limitController.text.trim()) ?? 0,
                          used: existing?.used ?? 0,
                          firstOrderOnly: existing?.firstOrderOnly ?? false,
                          active: active,
                        ));
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      } catch (e) {
                        setDialogState(() => saving = false);
                        if (ctx.mounted) showError(ctx, e);
                      }
                    },
              child: Text(saving ? 'Saving…' : 'Save coupon'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      showSuccess(context, 'Coupon saved.');
      _load();
    }
  }

  Future<void> _deleteCoupon(Coupon coupon) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete coupon?',
      body: 'Coupon ${coupon.code} will stop working on the shop.',
    );
    if (!ok) return;
    try {
      await AdminApi.deleteCoupon(coupon.id!);
      if (mounted) {
        showSuccess(context, 'Coupon deleted.');
        _load();
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  // -------------------------------------------------------------------------
  // Flash sales
  // -------------------------------------------------------------------------

  Future<void> _showSaleDialog([Sale? existing]) async {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final startController =
        TextEditingController(text: existing?.startDate ?? '');
    final endController =
        TextEditingController(text: existing?.endDate ?? '');
    var active = existing?.active ?? true;
    // Working copy of the sale's items, edited in the dialog.
    final items = List<SaleItem>.from(existing?.items ?? []);
    var saving = false;
    // Kept outside the StatefulBuilder so a rebuild (e.g. after picking
    // a product) does not wipe the in-progress item.
    Product? selectedProduct;
    final priceController = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(
              existing == null ? 'Add flash sale' : 'Edit flash sale',
              style: AppText.sectionTitle,
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FieldLabel('Name', required: true),
                  AppTextField(
                    controller: nameController,
                    hint: 'e.g. Eid flash sale',
                  ),
                  const SizedBox(height: AppSpacing.s100),
                  const FieldLabel('Start date', required: true),
                  AppTextField(
                    controller: startController,
                    hint: 'YYYY-MM-DD',
                    keyboardType: TextInputType.datetime,
                  ),
                  const SizedBox(height: AppSpacing.s100),
                  const FieldLabel('End date', required: true),
                  AppTextField(
                    controller: endController,
                    hint: 'YYYY-MM-DD',
                    keyboardType: TextInputType.datetime,
                  ),
                  const SizedBox(height: AppSpacing.s100),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active', style: AppText.body),
                    value: active,
                    onChanged: (v) => setDialogState(() => active = v),
                  ),
                  const SizedBox(height: AppSpacing.s100),
                  const FieldLabel('Sale items'),
                  if (items.isEmpty)
                    const Text(
                      'No items yet. Add one below.',
                      style: AppText.bodySecondary,
                    )
                  else
                    ...items.asMap().entries.map((entry) => Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.s50),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${_productName(entry.value.productId)} — ${formatTaka(entry.value.salePrice)}',
                                  style: AppText.body,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Remove item',
                                onPressed: () => setDialogState(
                                    () => items.removeAt(entry.key)),
                                icon: const Icon(
                                  PhosphorIconsBold.trash,
                                  size: 18,
                                  color: AppColors.bad,
                                ),
                              ),
                            ],
                          ),
                        )),
                  const SizedBox(height: AppSpacing.s100),
                  DropdownButtonFormField<int>(
                    value: selectedProduct?.id,
                    decoration:
                        const InputDecoration(hintText: 'Choose a product'),
                    items: _products
                        .map((p) => DropdownMenuItem<int>(
                              value: p.id,
                              child: Text(p.nameEn),
                            ))
                        .toList(),
                    onChanged: (v) => setDialogState(() {
                      selectedProduct = v == null
                          ? null
                          : _products.firstWhere((p) => p.id == v);
                    }),
                  ),
                  const SizedBox(height: AppSpacing.s75),
                  Row(
                    children: [
                      Expanded(
                        child: AppTextField(
                          controller: priceController,
                          hint: 'Sale price (৳)',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s75),
                      OutlinedButton(
                        onPressed: () {
                          final product = selectedProduct;
                          final price =
                              int.tryParse(priceController.text.trim());
                          if (product == null) {
                            showError(ctx, 'Choose a product first.');
                            return;
                          }
                          if (price == null || price <= 0) {
                            showError(ctx, 'Enter a sale price above 0.');
                            return;
                          }
                          if (items.any((i) => i.productId == product.id)) {
                            showError(ctx, 'That product is already in this sale.');
                            return;
                          }
                          setDialogState(() {
                            items.add(SaleItem(
                              saleId: existing?.id ?? 0,
                              productId: product.id,
                              salePrice: price,
                            ));
                            selectedProduct = null;
                            priceController.clear();
                          });
                        },
                        child: const Text('Add item'),
                      ),
                    ],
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
                        final name = nameController.text.trim();
                        if (name.isEmpty) {
                          showError(ctx, 'Enter a sale name.');
                          return;
                        }
                        if (startController.text.trim().isEmpty ||
                            endController.text.trim().isEmpty) {
                          showError(ctx, 'Enter start and end dates.');
                          return;
                        }
                        setDialogState(() => saving = true);
                        try {
                          await AdminApi.saveSale(
                            Sale(
                              id: existing?.id,
                              name: name,
                              startDate: startController.text.trim(),
                              endDate: endController.text.trim(),
                              active: active,
                            ),
                            items,
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop(true);
                        } catch (e) {
                          setDialogState(() => saving = false);
                          if (ctx.mounted) showError(ctx, e);
                        }
                      },
                child: Text(saving ? 'Saving…' : 'Save sale'),
              ),
            ],
          );
        },
      ),
    );
    if (saved == true && mounted) {
      showSuccess(context, 'Flash sale saved.');
      _load();
    }
  }

  Future<void> _deleteSale(Sale sale) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete flash sale?',
      body: 'Sale “${sale.name}” and its sale prices will be removed.',
    );
    if (!ok) return;
    try {
      await AdminApi.deleteSale(sale.id!);
      if (mounted) {
        showSuccess(context, 'Flash sale deleted.');
        _load();
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _toggleSale(Sale sale, bool active) async {
    try {
      await AdminApi.saveSale(
        Sale(
          id: sale.id,
          name: sale.name,
          startDate: sale.startDate,
          endDate: sale.endDate,
          active: active,
        ),
        sale.items,
      );
      if (mounted) _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  // -------------------------------------------------------------------------
  // Bundles
  // -------------------------------------------------------------------------

  Future<void> _showBundleDialog([Bundle? existing]) async {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final noteController = TextEditingController(text: existing?.note ?? '');
    final productIdsController = TextEditingController(
      text: existing == null ? '' : existing.productIds.join(', '),
    );
    final discountController = TextEditingController(
      text: existing == null ? '10' : '${existing.discountPct}',
    );
    var active = existing?.active ?? true;
    var saving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            existing == null ? 'Add bundle' : 'Edit bundle',
            style: AppText.sectionTitle,
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const FieldLabel('Name', required: true),
                AppTextField(controller: nameController, hint: 'e.g. Wedding bundle'),
                const SizedBox(height: AppSpacing.s100),
                const FieldLabel('Note'),
                AppTextField(
                  controller: noteController,
                  hint: 'Short note shown with the bundle',
                  maxLines: 2,
                ),
                const SizedBox(height: AppSpacing.s100),
                const FieldLabel('Product IDs', required: true),
                AppTextField(
                  controller: productIdsController,
                  hint: 'Comma-separated, e.g. 12, 15, 21',
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: AppSpacing.s100),
                const FieldLabel('Discount %', required: true),
                AppTextField(
                  controller: discountController,
                  hint: 'Max 10%',
                  keyboardType: TextInputType.number,
                ),
                const Text(
                  'Max 10% — the shop never discounts a bundle more than that.',
                  style: AppText.caption,
                ),
                const SizedBox(height: AppSpacing.s100),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active', style: AppText.body),
                  value: active,
                  onChanged: (v) => setDialogState(() => active = v),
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
                      final name = nameController.text.trim();
                      final productIds = productIdsController.text
                          .split(',')
                          .map((s) => int.tryParse(s.trim()))
                          .whereType<int>()
                          .toList();
                      var discount =
                          int.tryParse(discountController.text.trim());
                      if (name.isEmpty) {
                        showError(ctx, 'Enter a bundle name.');
                        return;
                      }
                      if (productIds.isEmpty) {
                        showError(ctx, 'Enter at least one product ID.');
                        return;
                      }
                      if (discount == null || discount < 0) {
                        showError(ctx, 'Enter a discount of 0–10%.');
                        return;
                      }
                      // Clamp to the DB cap (10%) before saving.
                      if (discount > 10) discount = 10;
                      setDialogState(() => saving = true);
                      try {
                        await AdminApi.saveBundle(Bundle(
                          id: existing?.id,
                          name: name,
                          note: noteController.text.trim(),
                          discountPct: discount!,
                          productIds: productIds,
                          active: active,
                        ));
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      } catch (e) {
                        setDialogState(() => saving = false);
                        if (ctx.mounted) showError(ctx, e);
                      }
                    },
              child: Text(saving ? 'Saving…' : 'Save bundle'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      showSuccess(context, 'Bundle saved.');
      _load();
    }
  }

  Future<void> _deleteBundle(Bundle bundle) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete bundle?',
      body: 'Bundle “${bundle.name}” will be removed from the shop.',
    );
    if (!ok) return;
    try {
      await AdminApi.deleteBundle(bundle.id!);
      if (mounted) {
        showSuccess(context, 'Bundle deleted.');
        _load();
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  // -------------------------------------------------------------------------
  // Build
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView();
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Coupons',
          subtitle: 'Codes shoppers enter at checkout.',
          trailing: FilledButton.icon(
            onPressed: () => _showCouponDialog(),
            icon: const Icon(PhosphorIconsBold.plus, size: 18),
            label: const Text('Add coupon'),
          ),
        ),
        if (_coupons.isEmpty)
          const EmptyState(
            icon: PhosphorIconsFill.ticket,
            title: 'No coupons yet',
            subtitle: 'Add a coupon to give shoppers a discount.',
          )
        else
          ..._coupons.map(_couponRow),
        const SizedBox(height: AppSpacing.s400),
        SectionHeader(
          title: 'Flash sales',
          subtitle: 'Timed sale prices on chosen products.',
          trailing: FilledButton.icon(
            onPressed: () => _showSaleDialog(),
            icon: const Icon(PhosphorIconsBold.plus, size: 18),
            label: const Text('Add flash sale'),
          ),
        ),
        if (_sales.isEmpty)
          const EmptyState(
            icon: PhosphorIconsFill.tag,
            title: 'No flash sales yet',
            subtitle: 'Add a flash sale to cut prices for a few days.',
          )
        else
          ..._sales.map(_saleCard),
        const SizedBox(height: AppSpacing.s400),
        SectionHeader(
          title: 'Bundles',
          subtitle: 'Sets of products sold together at a small discount.',
          trailing: FilledButton.icon(
            onPressed: () => _showBundleDialog(),
            icon: const Icon(PhosphorIconsBold.plus, size: 18),
            label: const Text('Add bundle'),
          ),
        ),
        if (_bundles.isEmpty)
          const EmptyState(
            icon: PhosphorIconsFill.package,
            title: 'No bundles yet',
            subtitle: 'Add a bundle to sell products together.',
          )
        else
          ..._bundles.map(_bundleRow),
      ],
    );
  }

  String _couponValueLabel(Coupon coupon) {
    switch (coupon.type) {
      case 'pct':
        return '${coupon.value}% off';
      case 'fixed':
        return '${formatTaka(coupon.value)} off';
      case 'ship':
        return 'Free delivery';
      default:
        return coupon.type;
    }
  }

  Widget _couponRow(Coupon coupon) {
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
                PhosphorIconsFill.ticket,
                size: AppIcons.size,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(width: AppSpacing.s100),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(coupon.code, style: AppText.cardTitle),
                  const SizedBox(height: 2),
                  Text(
                    '${_couponValueLabel(coupon)}'
                    '${coupon.minOrder > 0 ? ' · min ${formatTaka(coupon.minOrder)}' : ''}'
                    ' · used ${coupon.used}'
                    '${coupon.usageLimit > 0 ? ' / ${coupon.usageLimit}' : ''}',
                    style: AppText.bodySecondary,
                  ),
                ],
              ),
            ),
            StatusChip(coupon.active ? 'active' : 'inactive'),
            IconButton(
              tooltip: 'Edit coupon',
              onPressed: () => _showCouponDialog(coupon),
              icon: const Icon(PhosphorIconsBold.pencil, size: 18),
            ),
            IconButton(
              tooltip: 'Delete coupon',
              onPressed: () => _deleteCoupon(coupon),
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

  Widget _saleCard(Sale sale) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s100),
      child: AdminCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(sale.name, style: AppText.cardTitle),
                      const SizedBox(height: 2),
                      Text(
                        '${sale.startDate} → ${sale.endDate}',
                        style: AppText.bodySecondary,
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: sale.active,
                  onChanged: (v) => _toggleSale(sale, v),
                ),
                IconButton(
                  tooltip: 'Edit sale',
                  onPressed: () => _showSaleDialog(sale),
                  icon: const Icon(PhosphorIconsBold.pencil, size: 18),
                ),
                IconButton(
                  tooltip: 'Delete sale',
                  onPressed: () => _deleteSale(sale),
                  icon: const Icon(
                    PhosphorIconsBold.trash,
                    size: 18,
                    color: AppColors.bad,
                  ),
                ),
              ],
            ),
            if (sale.items.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: AppSpacing.s75),
                child: Text(
                  'No sale items yet — edit the sale to add one.',
                  style: AppText.bodySecondary,
                ),
              )
            else
              ...sale.items.map((item) => Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s50),
                    child: Row(
                      children: [
                        const Icon(
                          PhosphorIconsFill.tag,
                          size: 18,
                          color: AppColors.faint,
                        ),
                        const SizedBox(width: AppSpacing.s75),
                        Expanded(
                          child: Text(
                            _productName(item.productId),
                            style: AppText.body,
                          ),
                        ),
                        Text(
                          formatTaka(item.salePrice),
                          style: AppText.money,
                        ),
                      ],
                    ),
                  )),
          ],
        ),
      ),
    );
  }

  Widget _bundleRow(Bundle bundle) {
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
                PhosphorIconsFill.package,
                size: AppIcons.size,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(width: AppSpacing.s100),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(bundle.name, style: AppText.cardTitle),
                  const SizedBox(height: 2),
                  Text(
                    '${bundle.discountPct}% off · ${bundle.productIds.length} product${bundle.productIds.length == 1 ? '' : 's'}'
                    '${bundle.note.isNotEmpty ? ' · ${bundle.note}' : ''}',
                    style: AppText.bodySecondary,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Products: ${bundle.productIds.join(', ')}',
                    style: AppText.caption,
                  ),
                ],
              ),
            ),
            StatusChip(bundle.active ? 'active' : 'inactive'),
            IconButton(
              tooltip: 'Edit bundle',
              onPressed: () => _showBundleDialog(bundle),
              icon: const Icon(PhosphorIconsBold.pencil, size: 18),
            ),
            IconButton(
              tooltip: 'Delete bundle',
              onPressed: () => _deleteBundle(bundle),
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
}
