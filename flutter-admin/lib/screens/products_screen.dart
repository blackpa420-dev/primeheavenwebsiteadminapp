// Prime Heaven Admin — Products.
//
// List with search + category filter, full add/edit form (name EN/BN,
// category, status, price, old price with live discount %, stock, photo
// asset path, video URL, colour variants with per-colour stock, size
// variants with per-size extra price, size-guide toggle, description,
// slug, meta title/description), CSV bulk import, delete.
// Sold count is shown read-only — it is derived from orders, never edited.

import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../models.dart';
import '../services/admin_api.dart';
import '../supabase_client.dart';
import '../theme.dart';
import '../widgets/common.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  List<Product> _products = [];
  List<Category> _categories = [];
  bool _loading = true;
  String? _error;
  String _search = '';
  String? _categoryFilter;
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
      final results = await Future.wait([
        AdminApi.listProducts(search: _search, category: _categoryFilter),
        AdminApi.listCategories(),
      ]);
      if (!mounted) return;
      setState(() {
        _products = results[0] as List<Product>;
        _categories = results[1] as List<Category>;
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

  /// Display name for a category slug ("Innerwear > Gents Items"
  /// instead of the raw "innerwear-gents-items" slug in list rows).
  String _categoryName(String slug) {
    for (final c in _categories) {
      if (c.slug == slug) return c.nameEn;
    }
    return slug;
  }

  Future<void> _openForm({Product? product}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProductFormPage(
          product: product,
          categories: _categories,
        ),
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _importCsv() async {
    String? fileName;
    String? csvText;
    String? fileError;
    String? formatLabel;
    var found = 0;
    var previewNames = <String>[];

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dctx, setDialogState) {
          Future<void> pickFile() async {
            final XFile? picked = await openFile(
              acceptedTypeGroups: const <XTypeGroup>[
                XTypeGroup(label: 'CSV', extensions: <String>['csv']),
              ],
            );
            if (picked == null) return;
            try {
              final bytes = await picked.readAsBytes();
              final text = utf8.decode(bytes);
              final (n, label, names) =
                  AdminApi.previewCsvImport(text);
              setDialogState(() {
                fileName = picked.name;
                csvText = text;
                found = n;
                formatLabel = label;
                previewNames = names;
                fileError =
                    n == 0 ? 'No product lines found in this file.' : null;
              });
            } catch (_) {
              setDialogState(() {
                fileName = null;
                csvText = null;
                found = 0;
                formatLabel = null;
                previewNames = <String>[];
                fileError = 'This file is not a readable CSV file.';
              });
            }
          }

          final preview = previewNames;

          return AlertDialog(
            title: const Text('Import products (CSV)',
                style: AppTextStyles.sectionTitle),
            content: SingleChildScrollView(
              child: SizedBox(
                width: 480,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Pick a CSV file from your device. The app reads the file\'s own column names — name, price, stock, category, compare price and more are matched automatically. New categories are created for you.',
                      style: AppTextStyles.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    InkWell(
                      onTap: pickFile,
                      borderRadius: BorderRadius.circular(AppRadii.md),
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.raised,
                          borderRadius:
                              BorderRadius.circular(AppRadii.md),
                          border: Border.all(color: AppColors.faint),
                        ),
                        child: Row(
                          children: [
                            const Icon(PhosphorIconsFill.file,
                                size: 28, color: AppColors.accent),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: fileName == null
                                  ? const Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text('Choose CSV file',
                                            style:
                                                AppTextStyles.bodyBold),
                                        Text(
                                            'Tap to pick a .csv from your device',
                                            style:
                                                AppTextStyles.bodySmall),
                                      ],
                                    )
                                  : Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(fileName!,
                                            style:
                                                AppTextStyles.bodyBold,
                                            maxLines: 1,
                                            overflow:
                                                TextOverflow.ellipsis),
                                        Text('$found products found',
                                            style:
                                                AppTextStyles.bodySmall),
                                      ],
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (formatLabel != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(formatLabel!,
                          style: AppTextStyles.caption
                              .copyWith(color: AppColors.accent)),
                    ],
                    if (fileError != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(fileError!,
                          style: AppTextStyles.caption
                              .copyWith(color: AppColors.bad)),
                    ],
                    if (preview.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: AppColors.raised,
                          borderRadius:
                              BorderRadius.circular(AppRadii.md),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final line in preview)
                              Text(
                                line,
                                style: AppTextStyles.caption.copyWith(
                                    fontFamily: 'GeistMono'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dctx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: (csvText != null && found > 0)
                    ? () => Navigator.of(dctx).pop(true)
                    : null,
                child: const Text('Import'),
              ),
            ],
          );
        },
      ),
    );
    if (confirmed != true || csvText == null || csvText!.trim().isEmpty) {
      return;
    }
    try {
      final (imported, skipped) =
          await AdminApi.bulkImportProducts(csvText!);
      if (!mounted) return;
      showSuccess(
          context, 'Imported $imported products ($skipped skipped)');
      _load();
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    }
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
                hint: 'Search by name or SKU',
                onChanged: (v) {
                  _search = v;
                  _load();
                },
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            DropdownButton<String?>(
              value: _categoryFilter,
              hint: const Text('All categories'),
              items: [
                const DropdownMenuItem<String?>(
                    value: null, child: Text('All categories')),
                for (final c in _categories)
                  DropdownMenuItem<String?>(
                      value: c.slug, child: Text(c.nameEn)),
              ],
              onChanged: (v) {
                _categoryFilter = v;
                _load();
              },
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: _importCsv,
              icon: const Icon(PhosphorIconsBold.uploadSimple, size: 18),
              label: const Text('Import CSV'),
            ),
            const Spacer(),
            FilledButton.icon(
              onPressed: () => _openForm(),
              icon: const Icon(PhosphorIconsBold.plus, size: 18),
              label: const Text('Add product'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (_loading)
          const LoadingView()
        else if (_error != null)
          ErrorView(message: _error!, onRetry: _load)
        else if (_products.isEmpty)
          const EmptyState(
            icon: PhosphorIconsFill.package,
            title: 'No products yet',
            subtitle:
                'Add your first product — the shop starts empty and you add the real ones here.',
          )
        else
          Column(
            children: [
              for (final product in _products)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _ProductRow(
                    product: product,
                    categoryName: _categoryName(product.category),
                    onTap: () => _openForm(product: product),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _ProductRow extends StatelessWidget {
  final Product product;
  final String categoryName;
  final VoidCallback onTap;
  const _ProductRow({
    required this.product,
    required this.categoryName,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: AppThumb(src: product.image),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(product.nameEn,
                        style: AppTextStyles.bodyBold,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text('${product.sku} · $categoryName',
                        style: AppTextStyles.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(formatTaka(product.price),
                            style: AppTextStyles.bodyBold),
                        if (product.oldPrice > product.price) ...[
                          const SizedBox(width: 6),
                          Text(
                            '${formatTaka(product.oldPrice)} · ${product.discountPct}% off',
                            style: AppTextStyles.caption
                                .copyWith(color: AppColors.good),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: product.stock <= 0
                          ? AppColors.badSoft
                          : AppColors.accentSoft,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: Text(
                      product.stock <= 0
                          ? 'Out of stock'
                          : '${product.stock} in stock',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: product.stock <= 0
                            ? AppColors.bad
                            : AppColors.accent,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Edit',
                          style: AppTextStyles.label
                              .copyWith(color: AppColors.accent)),
                      const Icon(PhosphorIconsBold.caretRight,
                          size: 16, color: AppColors.accent),
                    ],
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

// ---------------------------------------------------------------------------
// Product add/edit form (full page)
// ---------------------------------------------------------------------------

class _VariantRow {
  final TextEditingController label = TextEditingController();
  final TextEditingController stock = TextEditingController();
  final TextEditingController extraPrice = TextEditingController();
  final TextEditingController image = TextEditingController();
  final TextEditingController size = TextEditingController();
  Uint8List? pickedBytes;
  String? pickedExt;
  String? pickedMime;
  void dispose() {
    label.dispose();
    stock.dispose();
    extraPrice.dispose();
    image.dispose();
    size.dispose();
  }
}

class ProductFormPage extends StatefulWidget {
  final Product? product;
  final List<Category> categories;
  const ProductFormPage({
    super.key,
    required this.product,
    required this.categories,
  });

  @override
  State<ProductFormPage> createState() => _ProductFormPageState();
}

class _ProductFormPageState extends State<ProductFormPage> {
  late final TextEditingController _nameEn;
  late final TextEditingController _nameBn;
  late final TextEditingController _price;
  late final TextEditingController _oldPrice;
  late final TextEditingController _stock;
  late final TextEditingController _image;
  late final TextEditingController _videoUrl;
  late final TextEditingController _slug;
  late final TextEditingController _description;
  late final TextEditingController _metaTitle;
  late final TextEditingController _metaDescription;
  late String _category;
  late String _status;
  late bool _sizeGuide;
  late List<_VariantRow> _colours;
  late List<_VariantRow> _sizes;
  bool _saving = false;
  bool _isNew = false;
  final List<String> _galleryUrls = [];
  final List<(Uint8List, String, String)> _galleryPicked = [];
  int _primaryIndex = 0;
  final TextEditingController _sizeNames = TextEditingController();
  Uint8List? _pickedMainBytes;
  String? _pickedMainExt;
  String? _pickedMainMime;

  Widget _galleryThumb(int i) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 72,
        height: 72,
        child: i < _galleryUrls.length
            ? AppThumb(src: _galleryUrls[i])
            : Image.memory(_galleryPicked[i - _galleryUrls.length].$1,
                fit: BoxFit.cover),
      ),
    );
  }

  Future<void> _pickManyPhotos() async {
    final files = await openFiles(acceptedTypeGroups: [
      const XTypeGroup(
          label: 'Images', extensions: ['png', 'jpg', 'jpeg', 'webp'])
    ]);
    for (final f in files) {
      if (_galleryUrls.length + _galleryPicked.length >= 25) break;
      final bytes = await f.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) continue;
      final ext = f.name.split('.').last.toLowerCase();
      _galleryPicked.add((
        bytes,
        ext == 'jpeg' ? 'jpg' : ext,
        ext == 'png'
            ? 'image/png'
            : (ext == 'webp' ? 'image/webp' : 'image/jpeg')
      ));
    }
    if (mounted) setState(() {});
  }

  Future<void> _pickPhoto(void Function(Uint8List, String, String) onPick) async {
    final picked = await openFile(acceptedTypeGroups: const <XTypeGroup>[
      XTypeGroup(
          label: 'Product photo',
          extensions: <String>['png', 'jpg', 'jpeg', 'webp']),
    ]);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (bytes.length > 5 * 1024 * 1024) {
      if (mounted) showError(context, 'Photo must be 5 MB or smaller');
      return;
    }
    final ext = picked.name.split('.').last.toLowerCase();
    onPick(bytes, ext == 'jpeg' ? 'jpg' : ext,
        ext == 'png' ? 'image/png' : (ext == 'webp' ? 'image/webp' : 'image/jpeg'));
  }

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _isNew = p == null;
    _nameEn = TextEditingController(text: p?.nameEn ?? '');
    _nameBn = TextEditingController(text: p?.nameBn ?? '');
    _price = TextEditingController(text: p == null ? '' : '${p.price}');
    _oldPrice =
        TextEditingController(text: p == null ? '' : '${p.oldPrice}');
    _stock = TextEditingController(text: p == null ? '' : '${p.stock}');
    _image = TextEditingController(text: p?.image ?? '');
    _videoUrl = TextEditingController(text: p?.videoUrl ?? '');
    _slug = TextEditingController(text: p?.slug ?? '');
    _description = TextEditingController(text: p?.description ?? '');
    _metaTitle = TextEditingController(text: p?.metaTitle ?? '');
    _metaDescription =
        TextEditingController(text: p?.metaDescription ?? '');
    _category = p?.category ??
        (widget.categories.isNotEmpty ? widget.categories.first.slug : '');
    _status = p?.status ?? 'active';
    _sizeGuide = p?.sizeGuide ?? false;
    _colours = [];
    _sizes = [];
    if (p != null) {
      _galleryUrls.addAll(p.gallery.where((g) => g.isNotEmpty));
      if (_galleryUrls.isEmpty && p.image.isNotEmpty) {
        _galleryUrls.add(p.image);
      }
      _primaryIndex = _galleryUrls.indexOf(p.image);
      if (_primaryIndex < 0) _primaryIndex = 0;
      _sizeNames.text = p.sizes.join(', ');
    }
    if (p != null) {
      final seenColours = <String>{};
      for (final v in p.variants) {
        final row = _VariantRow();
        row.label.text = v.label;
        if (v.kind == 'variant' || v.label.contains('|')) {
          final parts = v.label.split('|');
          row.label.text = parts.first;
          if (parts.length > 1) row.size.text = parts[1];
          row.stock.text = '${v.stock}';
          for (final c in p.colors) {
            if (c['n']?.toString() == row.label.text) {
              row.image.text = c['img']?.toString() ?? '';
            }
          }
          seenColours.add(v.label);
          _colours.add(row);
        } else if (v.kind == 'colour') {
          row.stock.text = '${v.stock}';
          for (final c in p.colors) {
            if (c['n']?.toString() == v.label) {
              row.image.text = c['img']?.toString() ?? '';
            }
          }
          seenColours.add(v.label);
          _colours.add(row);
        } else {
          row.stock.text = '${v.stock}';
          _sizes.add(row);
        }
      }
      for (final c in p.colors) {
        final name = c['n']?.toString() ?? '';
        if (name.isEmpty || name == 'Default' || seenColours.contains(name)) {
          continue;
        }
        final row = _VariantRow();
        row.label.text = name;
        row.image.text = c['img']?.toString() ?? '';
        row.stock.text = '${p.colorStock[name] ?? 0}';
        _colours.add(row);
      }
      if (_sizes.isEmpty) {
        for (final size in p.sizes) {
          final row = _VariantRow();
          row.label.text = size;
          _sizes.add(row);
        }
      }
    }
    _price.addListener(() => setState(() {}));
    _oldPrice.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    for (final c in [
      _nameEn,
      _nameBn,
      _price,
      _oldPrice,
      _stock,
      _image,
      _videoUrl,
      _slug,
      _description,
      _metaTitle,
      _metaDescription,
    ]) {
      c.dispose();
    }
    for (final r in [..._colours, ..._sizes]) {
      r.dispose();
    }
    super.dispose();
  }

  int get _discountPct {
    final price = int.tryParse(_price.text) ?? 0;
    final old = int.tryParse(_oldPrice.text) ?? 0;
    if (old <= 0 || price >= old) return 0;
    return ((old - price) / old * 100).round();
  }

  Future<void> _save() async {
    if (_nameEn.text.trim().isEmpty) {
      showError(context, 'Product name is required');
      return;
    }
    final price = int.tryParse(_price.text);
    final oldPrice = int.tryParse(_oldPrice.text) ?? price ?? 0;
    final stock = int.tryParse(_stock.text) ?? 0;
    if (price == null || price < 0) {
      showError(context, 'Enter a valid price');
      return;
    }
    setState(() => _saving = true);
    try {
      final isNew = _isNew;
      final id = isNew
          ? await AdminApi.nextProductId()
          : widget.product!.id;
      var slug = _slug.text.trim();
      if (slug.isEmpty) slug = AdminApi.slugFor(_nameEn.text.trim(), id);
      if (isNew) {
        // Keep slugs unique.
        final existing = await Supa.getOne('products', 'slug', slug);
        if (existing != null) slug = '$slug-$id';
      }
      var mainImage = _image.text.trim();
      if (_pickedMainBytes != null) {
        mainImage = await AdminApi.uploadProductImage(
            _pickedMainBytes!, _pickedMainExt!, _pickedMainMime!);
      }
      final colorMaps = <Map<String, dynamic>>[];
      final gallery = <String>[..._galleryUrls];
      for (final g in _galleryPicked) {
        gallery.add(await AdminApi.uploadProductImage(g.$1, g.$2, g.$3));
      }
      if (gallery.isNotEmpty) {
        final idx = _primaryIndex.clamp(0, gallery.length - 1);
        mainImage = gallery[idx];
      } else if (mainImage.isNotEmpty) {
        gallery.add(mainImage);
      }
      final seenColorNames = <String>{};
      for (final row in _colours) {
        if (row.label.text.trim().isEmpty) continue;
        var img = row.image.text.trim();
        if (row.pickedBytes != null) {
          img = await AdminApi.uploadProductImage(
              row.pickedBytes!, row.pickedExt!, row.pickedMime!);
        }
        if (seenColorNames.add(row.label.text.trim())) {
          colorMaps.add({
            'n': row.label.text.trim(),
            'c': '#888888',
            if (img.isNotEmpty) 'img': img,
          });
        }
        if (img.isNotEmpty && !gallery.contains(img)) gallery.add(img);
      }
      final product = Product(
        id: id,
        nameEn: _nameEn.text.trim(),
        nameBn: _nameBn.text.trim(),
        category: _category,
        status: _status,
        sku: isNew
            ? 'PH-${id.toString().padLeft(3, '0')}'
            : widget.product!.sku,
        price: price,
        oldPrice: oldPrice,
        stock: stock,
        image: mainImage,
        gallery: gallery,
        colors: colorMaps,
        colorStock: {for (final r in _colours) if (r.label.text.trim().isNotEmpty) r.label.text.trim(): int.tryParse(r.stock.text) ?? 0},
        sizes: _sizeNames.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
        rating: widget.product?.rating ?? 0,
        reviewCount: widget.product?.reviewCount ?? 0,
        material: widget.product?.material ?? '',
        occasion: widget.product?.occasion ?? '',
        specs: widget.product?.specs ?? const [],
        videoUrl: _videoUrl.text.trim(),
        sizeGuide: _sizeGuide,
        description: _description.text.trim(),
        slug: slug,
        metaTitle: _metaTitle.text.trim(),
        metaDescription: _metaDescription.text.trim(),
        soldCount: widget.product?.soldCount ?? 0,
      );
      final variants = <ProductVariant>[];
      for (final row in _colours) {
        if (row.label.text.trim().isEmpty) continue;
        variants.add(ProductVariant(
          productId: id,
          kind: 'colour',
          label: row.label.text.trim(),
          stock: int.tryParse(row.stock.text) ?? 0,
        ));
      }
      for (final sizeName in _sizeNames.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)) {
        variants.add(ProductVariant(
          productId: id,
          kind: 'size',
          label: sizeName,
          stock: 0,
        ));
      }
      for (final row in _colours) {
        if (row.label.text.trim().isEmpty) continue;
        variants.add(ProductVariant(
          productId: id,
          kind: 'colour',
          label: '${row.label.text.trim()}|${row.size.text.trim()}',
          stock: int.tryParse(row.stock.text) ?? 0,
        ));
      }
      await AdminApi.saveProduct(product, variants, isNew: isNew);
      if (!mounted) return;
      showSuccess(
          context, isNew ? 'Product added' : 'Product saved');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final p = widget.product;
    if (p == null) return;
    final ok = await confirmDialog(
      context,
      title: 'Delete product?',
      body:
          '"${p.nameEn}" will be removed from the shop. This cannot be undone.',
    );
    if (!ok) return;
    try {
      await AdminApi.deleteProduct(p.id);
      if (!mounted) return;
      showSuccess(context, 'Product deleted');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    }
  }

  Widget _variantSection({
    required String title,
    required String hint,
    required List<_VariantRow> rows,
    required bool isColour,
    required VoidCallback onAdd,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(title, style: AppTextStyles.bodyBold),
            const Spacer(),
            TextButton.icon(
              onPressed: onAdd,
              icon: const Icon(PhosphorIconsBold.plus, size: 16),
              label: const Text('Add'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: row.label,
                    decoration:
                        InputDecoration(hintText: hint),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                if (isColour) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: TextField(
                      controller: row.size,
                      decoration:
                          const InputDecoration(hintText: 'Size'),
                    ),
                  ),
                ],
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: TextField(
                    controller: row.stock,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      hintText: 'Quantity',
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => setState(() {
                    rows.remove(row);
                    row.dispose();
                  }),
                  icon: const Icon(PhosphorIconsBold.trash,
                      size: 18, color: AppColors.bad),
                ),
                ],
                ),
                if (isColour)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 52,
                            height: 52,
                            child: row.pickedBytes != null
                                ? Image.memory(row.pickedBytes!, fit: BoxFit.cover)
                                : AppThumb(src: row.image.text.trim()),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        OutlinedButton.icon(
                          onPressed: () => _pickPhoto((b, e, m) => setState(() {
                            row.pickedBytes = b;
                            row.pickedExt = e;
                            row.pickedMime = m;
                          })),
                          icon: const Icon(PhosphorIconsBold.uploadSimple, size: 16),
                          label: const Text('Colour photo'),
                        ),
                        if (row.image.text.isNotEmpty && row.pickedBytes == null)
                          const Padding(
                            padding: EdgeInsets.only(left: 8),
                            child: Text('Photo saved'),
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

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isNew ? 'Add product' : (p?.nameEn ?? 'Edit product'),
          style: AppTextStyles.pageTitle.copyWith(fontSize: 20),
        ),
        actions: [
          if (!_isNew)
            IconButton(
              onPressed: _delete,
              icon: const Icon(PhosphorIconsBold.trash,
                  color: AppColors.bad),
              tooltip: 'Delete product',
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.page),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const FieldLabel('Name (English)', required: true),
                AppTextField(
                    controller: _nameEn, hint: 'Product name in English'),
                const SizedBox(height: AppSpacing.md),
                const FieldLabel('Name (Bangla)'),
                AppTextField(controller: _nameBn, hint: 'বাংলা নাম লিখুন'),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FieldLabel('Category', required: true),
                          DropdownButtonFormField<String>(
                            value: _category,
                            // Without this the button sizes itself to its
                            // longest item ("Innerwear > Gents Items") and
                            // the row overflows the screen on phones.
                            isExpanded: true,
                            items: [
                              for (final c in widget.categories)
                                DropdownMenuItem(
                                    value: c.slug,
                                    child: Text(c.nameEn)),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _category = v);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FieldLabel('Status'),
                          DropdownButtonFormField<String>(
                            value: _status,
                            isExpanded: true,
                            items: const [
                              DropdownMenuItem(
                                  value: 'active',
                                  child: Text('Active')),
                              DropdownMenuItem(
                                  value: 'hidden',
                                  child: Text('Hidden')),
                              DropdownMenuItem(
                                  value: 'out_of_stock',
                                  child: Text('Out of stock')),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _status = v);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FieldLabel('Price (৳)', required: true),
                          AppTextField(
                            controller: _price,
                            keyboardType: TextInputType.number,
                            hint: '4500',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FieldLabel('Old price (৳)'),
                          AppTextField(
                            controller: _oldPrice,
                            keyboardType: TextInputType.number,
                            hint: '6000',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FieldLabel('Stock', required: true),
                          AppTextField(
                            controller: _stock,
                            keyboardType: TextInputType.number,
                            hint: '12',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (_discountPct > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Discount: $_discountPct% off',
                      style: AppTextStyles.bodyBold
                          .copyWith(color: AppColors.good),
                    ),
                  ),
                if (p != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'SKU ${p.sku} · ${p.soldCount} sold (from orders — not editable)',
                    style: AppTextStyles.caption,
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                const FieldLabel('Main photo (upload or image URL)'),
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 84,
                        height: 84,
                        child: _pickedMainBytes != null
                            ? Image.memory(_pickedMainBytes!, fit: BoxFit.cover)
                            : AppThumb(src: _image.text.trim()),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _pickPhoto((b, e, m) => setState(() {
                              _pickedMainBytes = b;
                              _pickedMainExt = e;
                              _pickedMainMime = m;
                            })),
                            icon: const Icon(PhosphorIconsBold.uploadSimple, size: 18),
                            label: const Text('Upload photo'),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          AppTextField(
                            controller: _image,
                            hint: 'or paste https://…',
                            onChanged: (_) => setState(() {}),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                const SizedBox(height: AppSpacing.md),
                FieldLabel(
                    'Product photos (${_galleryUrls.length + _galleryPicked.length}/25)'),
                const Text(
                    'Photo hold kore menu: Set as main / Remove. Drag kore order change koro.',
                    style: AppTextStyles.bodySmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var i = 0;
                        i < _galleryUrls.length + _galleryPicked.length;
                        i++)
                      DragTarget<int>(
                        onAcceptWithDetails: (d) => setState(() {
                          final from = d.data;
                          if (from == i) return;
                          final all = <Object>[
                            ..._galleryUrls,
                            ..._galleryPicked
                          ];
                          final item = all.removeAt(from);
                          all.insert(i, item);
                          _galleryUrls
                            ..clear()
                            ..addAll(all.whereType<String>());
                          _galleryPicked
                            ..clear()
                            ..addAll(all.whereType<
                                (Uint8List, String, String)>());
                          if (_primaryIndex == from) {
                            _primaryIndex = i;
                          }
                        }),
                        builder: (context, cand, rej) => LongPressDraggable<int>(
                          data: i,
                          feedback: SizedBox(
                            width: 72,
                            height: 72,
                            child: _galleryThumb(i),
                          ),
                          childWhenDragging: Opacity(
                              opacity: 0.35, child: _galleryThumb(i)),
                          child: GestureDetector(
                            onLongPress: () async {
                              final choice = await showModalBottomSheet<String>(
                                context: context,
                                builder: (_) => SafeArea(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ListTile(
                                        leading: const Icon(
                                            PhosphorIconsFill.star),
                                        title: const Text('Set as main'),
                                        onTap: () =>
                                            Navigator.pop(context, 'main'),
                                      ),
                                      ListTile(
                                        leading: const Icon(
                                            PhosphorIconsFill.trash),
                                        title: const Text('Remove'),
                                        onTap: () =>
                                            Navigator.pop(context, 'remove'),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                              if (choice == 'main') {
                                setState(() => _primaryIndex = i);
                              } else if (choice == 'remove') {
                                setState(() {
                                  if (i < _galleryUrls.length) {
                                    _galleryUrls.removeAt(i);
                                  } else {
                                    _galleryPicked
                                        .removeAt(i - _galleryUrls.length);
                                  }
                                  if (_primaryIndex > 0) _primaryIndex--;
                                });
                              }
                            },
                            child: Stack(
                              children: [
                                _galleryThumb(i),
                                if (i == _primaryIndex)
                                  Positioned(
                                    left: 4,
                                    bottom: 4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppColors.accent,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: const Text('MAIN',
                                          style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold)),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (_galleryUrls.length + _galleryPicked.length < 25)
                      OutlinedButton.icon(
                        onPressed: _pickManyPhotos,
                        icon: const Icon(PhosphorIconsBold.plus, size: 18),
                        label: const Text('Add photos'),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                const FieldLabel('Video URL'),
                AppTextField(
                  controller: _videoUrl,
                  hint: 'https://… (optional)',
                ),
                const SizedBox(height: AppSpacing.lg),
                const FieldLabel('Sizes first (comma separated)'),
                AppTextField(
                    controller: _sizeNames, hint: 'S, M, L, XL'),
                const SizedBox(height: AppSpacing.md),
                _variantSection(
                  title: 'Variants (colour + size + quantity)',
                  hint: 'Colour, e.g. Red',
                  rows: _colours,
                  isColour: true,
                  onAdd: () => setState(() => _colours.add(_VariantRow())),
                ),
                const SizedBox(height: AppSpacing.md),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show size guide',
                      style: AppTextStyles.bodyBold),
                  subtitle: const Text(
                      'Size guide only shows on the product page when this is on',
                      style: AppTextStyles.bodySmall),
                  value: _sizeGuide,
                  onChanged: (v) => setState(() => _sizeGuide = v),
                ),
                const SizedBox(height: AppSpacing.md),
                const FieldLabel('Description'),
                AppTextField(
                  controller: _description,
                  maxLines: 4,
                  hint: 'Product description…',
                ),
                const SizedBox(height: AppSpacing.md),
                const FieldLabel('Slug (URL)'),
                AppTextField(
                  controller: _slug,
                  hint: 'jamdani-saree (auto from name if empty)',
                ),
                const SizedBox(height: AppSpacing.md),
                const FieldLabel('Meta title'),
                AppTextField(controller: _metaTitle),
                const SizedBox(height: AppSpacing.md),
                const FieldLabel('Meta description'),
                AppTextField(
                  controller: _metaDescription,
                  maxLines: 3,
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(_isNew ? 'Add product' : 'Save changes'),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
