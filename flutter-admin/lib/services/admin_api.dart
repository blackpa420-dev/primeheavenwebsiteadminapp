// Prime Heaven Admin — typed API over Supabase PostgREST.
//
// Every method here mirrors a web Admin App action (same table, same
// columns, same RPC). Dashboard numbers are computed client-side from the
// rows, exactly like the web app. Business rules enforced by the DB are
// respected, never worked around:
//   * COD is never marked paid before delivery (DB trigger).
//   * Bundle discount never exceeds 10% (DB CHECK; clamped here too).
//   * sold_count / rating are derived from orders / approved reviews —
//     never hand-edited.
//   * Order totals always add up (DB CHECK); the admin never writes
//     totals, only status / courier / note / refund state.
//   * TrxID verification goes through the verify_payment RPC only.

import 'dart:typed_data';

import '../models.dart';
import '../supabase_client.dart';

// ---------------------------------------------------------------------------
// Dashboard aggregates (computed client-side, like the web app)
// ---------------------------------------------------------------------------

class ChartPoint {
  final String label;
  final int revenue;
  final int orders;
  const ChartPoint(this.label, this.revenue, this.orders);
}

class BestSeller {
  final int productId;
  final String name;
  final String image;
  final int sold;
  final int revenue;
  const BestSeller(this.productId, this.name, this.image, this.sold, this.revenue);
}

class CategorySale {
  final String category;
  final int revenue;
  final int orders;
  const CategorySale(this.category, this.revenue, this.orders);
}

class PaymentMethodStat {
  final String method;
  final int paid;
  final int orders;
  final int unpaid;
  const PaymentMethodStat(this.method, this.paid, this.orders, this.unpaid);
}

class DashboardData {
  final int ordersToday;
  final double ordersChangePct; // vs yesterday
  final int revenueToday;
  final int pendingCount;
  final int lowStockCount;
  final List<Product> lowStockItems;
  final List<ChartPoint> chart;
  final Map<String, int> pipeline; // status -> count
  final List<BestSeller> bestSellers;
  final List<CategorySale> categorySales;
  final List<PaymentMethodStat> paymentBreakdown;
  final List<Order> recentOrders;

  const DashboardData({
    required this.ordersToday,
    required this.ordersChangePct,
    required this.revenueToday,
    required this.pendingCount,
    required this.lowStockCount,
    required this.lowStockItems,
    required this.chart,
    required this.pipeline,
    required this.bestSellers,
    required this.categorySales,
    required this.paymentBreakdown,
    required this.recentOrders,
  });
}

class CustomerDetail {
  final Customer customer;
  final List<Order> orders;
  const CustomerDetail(this.customer, this.orders);
}

class AdminApi {
  // -------------------------------------------------------------------------
  // Settings (key/value rows; missing keys fall back to AppSettings.defaults)
  // -------------------------------------------------------------------------

  static Future<AppSettings> getSettings() async {
    final rows = await Supa.list('settings', select: 'key,value', limit: 500);
    final values = <String, String>{
      for (final r in rows) r['key'].toString(): r['value'].toString(),
    };
    return AppSettings(values);
  }

  static Future<void> saveSetting(String key, String value) async {
    final existing =
        await Supa.getOne('settings', 'key', key, select: 'key');
    if (existing == null) {
      await Supa.insert('settings', {'key': key, 'value': value});
    } else {
      await Supa.update('settings', 'key', key, {'value': value});
    }
  }


  // -------------------------------------------------------------------------
  // Store logo (Supabase Storage bucket store-assets + settings rows).
  // Saving a new logo deletes the previous file from Storage, so only
  // one logo file ever stays in the bucket.
  // -------------------------------------------------------------------------

  static const String storeLogoBucket = 'store-assets';

  /// Uploads [bytes] as the new store logo, points the settings rows at
  /// it (the website reads store_logo_url), then deletes the old file.
  /// Returns the public URL and whether the old file was deleted.
  static Future<(String, bool)> uploadStoreLogo(
    Uint8List bytes,
    String extension,
    String contentType,
  ) async {
    final settings = await getSettings();
    final oldPath = settings.get('store_logo_path');
    final path =
        'store-logo/${DateTime.now().millisecondsSinceEpoch}.$extension';
    await Supa.uploadStorageObject(storeLogoBucket, path, bytes, contentType);
    final url = Supa.publicStorageUrl(storeLogoBucket, path);
    try {
      await saveSetting('store_logo_url', url);
      await saveSetting('store_logo_path', path);
    } catch (_) {
      // Settings did not save: remove the just-uploaded file so the
      // bucket never collects orphans, then surface the real error.
      try {
        await Supa.deleteStorageObject(storeLogoBucket, path);
      } catch (_) {}
      rethrow;
    }
    var oldDeleted = true;
    if (oldPath.isNotEmpty && oldPath != path) {
      try {
        await Supa.deleteStorageObject(storeLogoBucket, oldPath);
      } catch (_) {
        oldDeleted = false;
      }
    }
    return (url, oldDeleted);
  }

  /// Clears the store logo: settings rows emptied (website falls back to
  /// the built-in logo) and the file deleted from Storage.
  /// Upload a category image to the same public bucket; returns its URL.
  static Future<String> uploadFavicon(
      Uint8List bytes, String extension, String contentType) async {
    final settings = await getSettings();
    final oldPath = settings.get('favicon_path');
    final path = 'favicon/${DateTime.now().millisecondsSinceEpoch}.$extension';
    await Supa.uploadStorageObject(storeLogoBucket, path, bytes, contentType);
    final url = Supa.publicStorageUrl(storeLogoBucket, path);
    await saveSetting('favicon_url', url);
    await saveSetting('favicon_path', path);
    if (oldPath.isNotEmpty && oldPath != path) {
      try { await Supa.deleteStorageObject(storeLogoBucket, oldPath); } catch (_) {}
    }
    return url;
  }

  static Future<String> uploadCategoryImage(
      Uint8List bytes, String extension, String contentType) async {
    final path =
        'categories/${DateTime.now().millisecondsSinceEpoch}.$extension';
    await Supa.uploadStorageObject(storeLogoBucket, path, bytes, contentType);
    return Supa.publicStorageUrl(storeLogoBucket, path);
  }

  static Future<String> uploadBannerImage(
      Uint8List bytes, String extension, String contentType) async {
    final path =
        'banners/${DateTime.now().millisecondsSinceEpoch}.$extension';
    await Supa.uploadStorageObject(storeLogoBucket, path, bytes, contentType);
    return Supa.publicStorageUrl(storeLogoBucket, path);
  }

  static Future<String> uploadProductImage(
      Uint8List bytes, String extension, String contentType) async {
    final path =
        'products/${DateTime.now().millisecondsSinceEpoch}-${bytes.length}.$extension';
    await Supa.uploadStorageObject(storeLogoBucket, path, bytes, contentType);
    return Supa.publicStorageUrl(storeLogoBucket, path);
  }

  static Future<bool> removeStoreLogo() async {
    final settings = await getSettings();
    final oldPath = settings.get('store_logo_path');
    await saveSetting('store_logo_url', '');
    await saveSetting('store_logo_path', '');
    if (oldPath.isEmpty) return true;
    try {
      await Supa.deleteStorageObject(storeLogoBucket, oldPath);
      return true;
    } catch (_) {
      return false;
    }
  }

  // -------------------------------------------------------------------------
  // Products
  // -------------------------------------------------------------------------

  static Future<List<Product>> listProducts({
    String? search,
    String? category,
  }) async {
    final params = <String, String>{'order': 'id.desc'};
    if (category != null && category.isNotEmpty) {
      params['category'] = 'eq.$category';
    }
    if (search != null && search.trim().isNotEmpty) {
      final q = search.trim();
      params['or'] =
          '(name_en.ilike.*$q*,name_bn.ilike.*$q*,sku.ilike.*$q*)';
    }
    final rows = await Supa.list('products', params: params, limit: 500);
    return rows.map(Product.fromJson).toList();
  }

  static Future<Product> getProduct(int id) async {
    final row = await Supa.getOne('products', 'id', id);
    if (row == null) throw const SupabaseException('Product not found');
    final product = Product.fromJson(row);
    final variants = await Supa.list(
      'product_variants',
      params: {'product_id': 'eq.$id', 'order': 'position.asc'},
      limit: 200,
    );
    product.variants =
        variants.map(ProductVariant.fromJson).toList();
    return product;
  }

  static Future<int> nextProductId() async {
    final rows = await Supa.list(
      'products',
      select: 'id',
      params: {'order': 'id.desc'},
      limit: 1,
    );
    if (rows.isEmpty) return 1;
    return (rows.first['id'] as num).toInt() + 1;
  }

  static String slugFor(String nameEn, int id) {
    var slug = nameEn
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (slug.isEmpty) slug = 'product-$id';
    return slug;
  }

  /// Insert (isNew) or update a product, then rewrite its variants.
  /// Returns the saved product row.
  static Future<Product> saveProduct(
    Product product,
    List<ProductVariant> variants, {
    required bool isNew,
  }) async {
    final body = product.toJson();
    // discount_pct is GENERATED in the DB — never send it.
    body.remove('discount_pct');
    Map<String, dynamic> saved;
    if (isNew) {
      saved = await Supa.insert('products', body);
    } else {
      saved = await Supa.update('products', 'id', product.id, body);
    }
    final savedProduct = Product.fromJson(saved);
    // Rewrite variants: delete all, then insert the new set.
    await Supa.delete(
        'product_variants', 'product_id', savedProduct.id);
    for (var i = 0; i < variants.length; i++) {
      final v = variants[i];
      await Supa.insert('product_variants', {
        'product_id': savedProduct.id,
        'kind': v.kind,
        'label': v.label,
        'extra_price': v.extraPrice,
        'stock': v.stock,
        'position': i,
      });
    }
    savedProduct.variants = variants;
    return savedProduct;
  }

  static Future<void> deleteProduct(int id) async {
    await Supa.delete('products', 'id', id);
  }

  /// CSV bulk import that reads the FILE's own format instead of demanding
  /// one fixed column order.
  ///
  /// 1. A real CSV parser: quoted fields, commas inside quotes, escaped
  ///    quotes (""), \r\n and \n endings, newlines inside quoted fields.
  /// 2. Header auto-detect: the first row's column NAMES are matched
  ///    (name, price, stock, category, compare price / old price, sku,
  ///    description, images, meta title/description). Any order, any
  ///    extra columns. If the file has no header row, the old simple
  ///    format is assumed: name, category slug, price, old price, stock.
  /// 3. Categories are resolved by slug, then by display name; a missing
  ///    category is created from the file's own name (so an export file
  ///    just works). A file with no category column lands in "General".
  /// 4. Old price comes from compare price when present, otherwise the
  ///    price itself (no discount) — a missing old price no longer
  ///    rejects the row. Missing stock defaults to 0.
  /// 5. Images: first URL becomes the product image, all URLs the
  ///    gallery. Description is stored as plain text (HTML stripped).
  /// Variants (size/colour rows) are NOT imported by this pass — the
  /// product imports with its base price/stock.
  /// Returns (imported, skipped).
  static Future<(int, int)> bulkImportProducts(String csv) async {
    final rows = parseCsvRows(csv);
    final preview = _csvLayout(rows);
    final cols = preview.$1;
    final data = preview.$2;
    if (cols.isEmpty || data.isEmpty) return (0, 0);

    final categories = await listCategories();
    final bySlug = {for (final c in categories) c.slug: c};
    final byName = {
      for (final c in categories) c.nameEn.toLowerCase(): c,
    };
    var imported = 0;
    var skipped = 0;
    for (final row in data) {
      final name = _csvCell(row, cols['name']);
      final price = _parseMoney(_csvCell(row, cols['price']));
      if (name.isEmpty || price == null) {
        skipped++;
        continue;
      }
      final oldPrice = _parseMoney(_csvCell(row, cols['oldPrice'])) ?? price;
      final stockText = _csvCell(row, cols['stock']);
      final stock = stockText.isEmpty ? 0 : _parseInt(stockText);
      if (stock == null) {
        skipped++;
        continue;
      }
      try {
        final categorySlug = await _resolveImportCategory(
          _csvCell(row, cols['category']),
          categories,
          bySlug,
          byName,
        );
        final id = await nextProductId();
        final slug = slugFor(name, id);
        final existing = await Supa.getOne('products', 'slug', slug);
        final finalSlug = existing == null ? slug : '$slug-$id';
        final imageUrls = _csvImageUrls(_csvCell(row, cols['images']));
        final body = <String, dynamic>{
          'id': id,
          'name_en': name,
          'category': categorySlug,
          'price': price,
          'old_price': oldPrice,
          'stock': stock,
          'sku': _csvCell(row, cols['sku']).isEmpty
              ? 'PH-${id.toString().padLeft(3, '0')}'
              : _csvCell(row, cols['sku']),
          'slug': finalSlug,
          'status': 'active',
        };
        final description =
            _plainText(_csvCell(row, cols['description']));
        if (description.isNotEmpty) body['description'] = description;
        if (imageUrls.isNotEmpty) {
          body['image'] = imageUrls.first;
          body['gallery'] = imageUrls.take(8).toList();
        }
        final metaTitle = _csvCell(row, cols['metaTitle']);
        if (metaTitle.isNotEmpty) body['meta_title'] = metaTitle;
        final metaDescription = _csvCell(row, cols['metaDescription']);
        if (metaDescription.isNotEmpty) {
          body['meta_description'] = metaDescription;
        }
        await Supa.insert('products', body);
        imported++;
      } catch (_) {
        skipped++;
      }
    }
    return (imported, skipped);
  }

  /// Preview for the import dialog: (rows that would import, a short
  /// human-readable description of the detected format, first product
  /// names). No database calls — category is never a blocker here
  /// because missing categories are created during the real import.
  static (int, String, List<String>) previewCsvImport(String text) {
    final rows = parseCsvRows(text);
    final layout = _csvLayout(rows);
    final cols = layout.$1;
    final data = layout.$2;
    if (cols.isEmpty || data.isEmpty) {
      return (0, 'No product rows found in this file.', const []);
    }
    var count = 0;
    final names = <String>[];
    for (final row in data) {
      final name = _csvCell(row, cols['name']);
      final price = _parseMoney(_csvCell(row, cols['price']));
      if (name.isEmpty || price == null) continue;
      count++;
      if (names.length < 3) names.add(name);
    }
    const friendly = {
      'name': 'name',
      'price': 'price',
      'stock': 'stock',
      'category': 'category',
      'oldPrice': 'old price',
      'sku': 'sku',
      'description': 'description',
      'images': 'images',
    };
    final found = [
      for (final k in ['name', 'price', 'stock', 'category', 'oldPrice', 'sku', 'description', 'images'])
        if (cols.containsKey(k)) friendly[k]!,
    ];
    final label = layout.$3
        ? 'Detected columns: ${found.join(' · ')}'
        : 'Simple format: name, category, price, old price, stock';
    return (count, label, names);
  }

  /// Split CSV text into rows of fields. Understands quoted fields
  /// ("..."), escaped quotes (""), commas and newlines inside quotes,
  /// and \r\n / \n line endings.
  static List<List<String>> parseCsvRows(String text) {
    final rows = <List<String>>[];
    var row = <String>[];
    final field = StringBuffer();
    var inQuotes = false;
    var i = 0;
    while (i < text.length) {
      final ch = text[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            field.write('"');
            i += 2;
          } else {
            inQuotes = false;
            i++;
          }
        } else {
          field.write(ch);
          i++;
        }
      } else if (ch == '"') {
        // An opening quote only starts a quoted field at the very start
        // of a field; anywhere else it is a literal character.
        if (field.isEmpty) {
          inQuotes = true;
        } else {
          field.write(ch);
        }
        i++;
      } else if (ch == ',') {
        row.add(field.toString().trim());
        field.clear();
        i++;
      } else if (ch == '\n' || ch == '\r') {
        if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
        row.add(field.toString().trim());
        field.clear();
        if (row.any((f) => f.isNotEmpty)) rows.add(row);
        row = <String>[];
        i++;
      } else {
        field.write(ch);
        i++;
      }
    }
    if (field.isNotEmpty || row.isNotEmpty) {
      row.add(field.toString().trim());
      if (row.any((f) => f.isNotEmpty)) rows.add(row);
    }
    return rows;
  }

  /// Detect the file's layout: (column-name -> index, data rows,
  /// hasHeader). A first row with a 'name' column, or with at least two
  /// recognised column names, counts as a header. Otherwise the old
  /// positional format is assumed.
  static (Map<String, int>, List<List<String>>, bool) _csvLayout(
    List<List<String>> rows,
  ) {
    if (rows.isEmpty) return (const {}, const [], false);
    final headerCols = _detectCsvColumns(rows.first);
    final hasHeader =
        headerCols.containsKey('name') || headerCols.length >= 2;
    if (hasHeader) {
      return (headerCols, rows.skip(1).toList(), true);
    }
    return (
      const {
        'name': 0,
        'category': 1,
        'price': 2,
        'oldPrice': 3,
        'stock': 4,
      },
      rows,
      false,
    );
  }

  /// Match header names (case/space/punctuation-insensitive) to the
  /// fields the importer knows.
  static Map<String, int> _detectCsvColumns(List<String> header) {
    final map = <String, int>{};
    for (var i = 0; i < header.length; i++) {
      final h =
          header[i].toLowerCase().replaceAll(RegExp(r'[\s_\-]+'), '');
      switch (h) {
        case 'name':
        case 'productname':
        case 'title':
        case 'product':
          map.putIfAbsent('name', () => i);
        case 'price':
        case 'saleprice':
        case 'sellingprice':
          map.putIfAbsent('price', () => i);
        case 'stock':
        case 'qty':
        case 'quantity':
        case 'inventory':
          map.putIfAbsent('stock', () => i);
        case 'category':
        case 'categoryname':
        case 'categoryslug':
        case 'cat':
          map.putIfAbsent('category', () => i);
        case 'oldprice':
        case 'compareprice':
        case 'compareatprice':
        case 'mrp':
        case 'regularprice':
          map.putIfAbsent('oldPrice', () => i);
        case 'sku':
        case 'productsku':
          map.putIfAbsent('sku', () => i);
        case 'brand':
          map.putIfAbsent('brand', () => i);
        case 'description':
        case 'desc':
        case 'details':
          map.putIfAbsent('description', () => i);
        case 'images':
        case 'image':
        case 'imageurl':
        case 'imageurls':
        case 'photo':
        case 'photos':
          map.putIfAbsent('images', () => i);
        case 'metatitle':
        case 'seotitle':
          map.putIfAbsent('metaTitle', () => i);
        case 'metadescription':
        case 'seodescription':
          map.putIfAbsent('metaDescription', () => i);
      }
    }
    return map;
  }

  static String _csvCell(List<String> row, int? index) {
    if (index == null || index < 0 || index >= row.length) return '';
    return row[index];
  }

  /// Parse a money value: plain ints, decimals (rounded), and values
  /// with thousand separators or a currency mark.
  static int? _parseMoney(String s) {
    final t = s.replaceAll(RegExp(r'[,\s৳$]'), '').trim();
    if (t.isEmpty) return null;
    final asInt = int.tryParse(t);
    if (asInt != null) return asInt;
    final asDouble = double.tryParse(t);
    return asDouble?.round();
  }

  static int? _parseInt(String s) {
    final t = s.trim();
    final asInt = int.tryParse(t);
    if (asInt != null) return asInt;
    final asDouble = double.tryParse(t);
    return asDouble?.toInt();
  }

  /// Resolve the file's category value to a slug, creating the category
  /// when it does not exist yet. An empty value lands in "General".
  static Future<String> _resolveImportCategory(
    String raw,
    List<Category> all,
    Map<String, Category> bySlug,
    Map<String, Category> byName,
  ) async {
    final name = raw.trim();
    if (name.isEmpty) return _ensureImportCategory('General', all, bySlug, byName);
    final slugGuess = _slugify(name);
    if (bySlug.containsKey(slugGuess)) return slugGuess;
    final byNameHit = byName[name.toLowerCase()];
    if (byNameHit != null) return byNameHit.slug;
    if (bySlug.containsKey(name.toLowerCase())) return name.toLowerCase();
    return _ensureImportCategory(name, all, bySlug, byName);
  }

  static Future<String> _ensureImportCategory(
    String name,
    List<Category> all,
    Map<String, Category> bySlug,
    Map<String, Category> byName,
  ) async {
    final slug = _slugify(name);
    if (bySlug.containsKey(slug)) return slug;
    final maxPos =
        all.map((c) => c.position).fold(0, (a, b) => a > b ? a : b);
    final created = await saveCategory(Category(
      id: 0,
      slug: slug,
      nameEn: name,
      nameBn: '',
      position: maxPos + 1,
    ));
    all.add(created);
    bySlug[slug] = created;
    byName[name.toLowerCase()] = created;
    return slug;
  }

  static String _slugify(String name) {
    var slug = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (slug.isEmpty) slug = 'category';
    return slug;
  }

  /// Image URLs from the file's images field (pipe-separated URLs in
  /// export files, or a single URL).
  static List<String> _csvImageUrls(String raw) {
    return raw
        .split('|')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && e.startsWith('http'))
        .toList();
  }

  /// Strip HTML tags and common entities to plain text.
  static String _plainText(String html) {
    var t = html.replaceAll(RegExp(r'<[^>]*>'), ' ');
    t = t
        .replaceAll('&amp;', '&')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
    return t.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  // -------------------------------------------------------------------------
  // Categories
  // -------------------------------------------------------------------------

  static Future<List<Category>> listCategories() async {
    final rows = await Supa.list(
      'categories',
      params: {'order': 'position.asc'},
      limit: 200,
    );
    final categories = rows.map(Category.fromJson).toList();
    final products = await Supa.list('products', select: 'category');
    final counts = <String, int>{};
    for (final p in products) {
      final c = p['category']?.toString() ?? '';
      counts[c] = (counts[c] ?? 0) + 1;
    }
    for (final c in categories) {
      c.productCount = counts[c.slug] ?? 0;
    }
    return categories;
  }

  static Future<Category> saveCategory(Category category) async {
    if (category.id == 0) {
      final saved = await Supa.insert('categories', category.toJson());
      return Category.fromJson(saved);
    }
    final old = await Supa.getOne('categories', 'id', category.id);
    final oldSlug = old?['slug']?.toString() ?? category.slug;
    if (oldSlug != category.slug) {
      // Slug rename: create new row, move products/banners/children, delete old.
      final created = await Supa.insert('categories', category.toJson());
      final newCat = Category.fromJson(created);
      await Supa.update('products', 'category', oldSlug,
          {'category': category.slug});
      await Supa.update('banners', 'link_category', oldSlug,
          {'link_category': category.slug});
      await Supa.update('categories', 'parent_id', category.id,
          {'parent_id': newCat.id});
      await Supa.delete('categories', 'id', category.id);
      return newCat;
    }
    final saved = await Supa.update(
        'categories', 'id', category.id, category.toJson());
    return Category.fromJson(saved);
  }

  static Future<void> deleteCategory(int id) async {
    await Supa.delete('categories', 'id', id);
  }

  static Future<void> setCategoryVisible(int id, bool visible) async {
    await Supa.update('categories', 'id', id, {'visible': visible});
  }

  // -------------------------------------------------------------------------
  // Orders
  // -------------------------------------------------------------------------

  static Future<List<Order>> listOrders({
    String? search,
    String? status,
  }) async {
    final params = <String, String>{'order': 'created_at.desc'};
    if (status != null && status.isNotEmpty) {
      params['status'] = 'eq.$status';
    }
    if (search != null && search.trim().isNotEmpty) {
      final q = search.trim();
      params['or'] =
          '(number.ilike.*$q*,phone.ilike.*$q*,customer_name.ilike.*$q*)';
    }
    final rows = await Supa.list('orders', params: params, limit: 300);
    return rows.map(Order.fromJson).toList();
  }

  static Future<Order> getOrder(int id) async {
    final row = await Supa.getOne('orders', 'id', id);
    if (row == null) throw const SupabaseException('Order not found');
    final order = Order.fromJson(row);
    final items = await Supa.list(
      'order_items',
      params: {'order_id': 'eq.$id', 'order': 'id.asc'},
      limit: 200,
    );
    order.items = items.map(OrderItem.fromJson).toList();
    return order;
  }

  static Future<Payment?> getOrderPayment(int orderId) async {
    final row = await Supa.getOne('payments', 'order_id', orderId);
    return row == null ? null : Payment.fromJson(row);
  }

  static Future<void> updateOrderStatus(int id, String status) async {
    await Supa.update('orders', 'id', id, {'status': status});
  }

  static Future<void> updateOrderDelivery(
    int id, {
    required String courier,
    required String trackingNo,
  }) async {
    await Supa.update('orders', 'id', id, {
      'courier': courier,
      'courier_tracking_no': trackingNo,
    });
  }

  static Future<void> saveOrderNote(int id, String note) async {
    await Supa.update('orders', 'id', id, {'internal_note': note});
  }

  static Future<void> markRefundSent(int id) async {
    await Supa.update('orders', 'id', id, {'refund_status': 'refunded'});
  }

  /// Returned / cancelled orders, for the returns panel.
  static Future<List<Order>> listReturns() async {
    final rows = await Supa.list(
      'orders',
      params: {
        'status': 'in.(returned,cancelled)',
        'order': 'created_at.desc',
      },
      limit: 200,
    );
    return rows.map(Order.fromJson).toList();
  }

  // -------------------------------------------------------------------------
  // Customers
  // -------------------------------------------------------------------------

  static Future<List<Customer>> listCustomers({String? search}) async {
    final params = <String, String>{'order': 'total_spent.desc'};
    if (search != null && search.trim().isNotEmpty) {
      final q = search.trim();
      params['or'] = '(name.ilike.*$q*,phone.ilike.*$q*)';
    }
    final rows = await Supa.list('customers', params: params, limit: 300);
    return rows.map(Customer.fromJson).toList();
  }

  static Future<CustomerDetail> getCustomer(int id) async {
    final row = await Supa.getOne('customers', 'id', id);
    if (row == null) throw const SupabaseException('Customer not found');
    final orders = await Supa.list(
      'orders',
      params: {'customer_id': 'eq.$id', 'order': 'created_at.desc'},
      limit: 200,
    );
    return CustomerDetail(
      Customer.fromJson(row),
      orders.map(Order.fromJson).toList(),
    );
  }

  static Future<Customer> addCustomer(Customer customer) async {
    final saved = await Supa.insert('customers', customer.toJson());
    return Customer.fromJson(saved);
  }

  // -------------------------------------------------------------------------
  // Payments
  // -------------------------------------------------------------------------

  static Future<List<Payment>> listPayments() async {
    final rows = await Supa.list(
      'payments',
      select:
          '*,orders(number,customer_name,phone,payment_method,total,status,created_at)',
      params: {'order': 'created_at.desc'},
      limit: 300,
    );
    return rows.map(Payment.fromJson).toList();
  }

  /// Manual TrxID verification. The RPC refuses when the method is COD,
  /// the order is already paid, the amount does not match the order total,
  /// or the TrxID was already used on another order.
  static Future<Map<String, dynamic>> verifyPayment(
    int orderId,
    String trxId,
    int amount,
  ) async {
    final result = await Supa.rpc('verify_payment', {
      'p_order_id': orderId,
      'p_trx_id': trxId,
      'p_amount': amount,
    });
    if (result is Map<String, dynamic>) return result;
    return {'status': 'paid'};
  }

  // -------------------------------------------------------------------------
  // Coupons, flash sales, bundles
  // -------------------------------------------------------------------------

  static Future<List<Coupon>> listCoupons() async {
    final rows = await Supa.list(
      'coupons',
      params: {'order': 'id.desc'},
      limit: 200,
    );
    return rows.map(Coupon.fromJson).toList();
  }

  static Future<Coupon> saveCoupon(Coupon coupon) async {
    if (coupon.id == null) {
      final saved = await Supa.insert('coupons', coupon.toJson());
      return Coupon.fromJson(saved);
    }
    final saved = await Supa.update(
        'coupons', 'id', coupon.id!, coupon.toJson());
    return Coupon.fromJson(saved);
  }

  static Future<void> deleteCoupon(int id) async {
    await Supa.delete('coupons', 'id', id);
  }

  static Future<List<Sale>> listSales() async {
    final rows = await Supa.list(
      'sales',
      params: {'order': 'id.desc'},
      limit: 100,
    );
    final sales = rows.map(Sale.fromJson).toList();
    for (final sale in sales) {
      final items = await Supa.list(
        'sale_items',
        params: {'sale_id': 'eq.${sale.id}'},
        limit: 200,
      );
      sale.items = items.map(SaleItem.fromJson).toList();
    }
    return sales;
  }

  static Future<Sale> saveSale(Sale sale, List<SaleItem> items) async {
    Map<String, dynamic> saved;
    if (sale.id == null) {
      saved = await Supa.insert('sales', {
        'name': sale.name,
        'start_date': sale.startDate,
        'end_date': sale.endDate,
        'active': sale.active,
      });
    } else {
      saved = await Supa.update('sales', 'id', sale.id!, {
        'name': sale.name,
        'start_date': sale.startDate,
        'end_date': sale.endDate,
        'active': sale.active,
      });
    }
    final saleId = (saved['id'] as num).toInt();
    await Supa.delete('sale_items', 'sale_id', saleId);
    for (final item in items) {
      await Supa.insert('sale_items', {
        'sale_id': saleId,
        'product_id': item.productId,
        'sale_price': item.salePrice,
      });
    }
    final result = Sale.fromJson(saved);
    result.items = items;
    return result;
  }

  static Future<void> deleteSale(int id) async {
    await Supa.delete('sales', 'id', id);
  }

  static Future<List<Bundle>> listBundles() async {
    final rows = await Supa.list(
      'bundles',
      params: {'order': 'id.desc'},
      limit: 100,
    );
    return rows.map(Bundle.fromJson).toList();
  }

  static Future<Bundle> saveBundle(Bundle bundle) async {
    if (bundle.id == null) {
      final saved = await Supa.insert('bundles', bundle.toJson());
      return Bundle.fromJson(saved);
    }
    final saved =
        await Supa.update('bundles', 'id', bundle.id!, bundle.toJson());
    return Bundle.fromJson(saved);
  }

  static Future<void> deleteBundle(int id) async {
    await Supa.delete('bundles', 'id', id);
  }

  // -------------------------------------------------------------------------
  // Delivery zones
  // -------------------------------------------------------------------------

  static Future<List<DeliveryZone>> listDeliveryZones() async {
    final rows = await Supa.list('delivery_zones', limit: 10);
    return rows.map(DeliveryZone.fromJson).toList();
  }

  static Future<void> saveDeliveryZone(DeliveryZone zone) async {
    if (zone.id == null) {
      await Supa.insert('delivery_zones', zone.toJson());
    } else {
      await Supa.update(
          'delivery_zones', 'id', zone.id!, zone.toJson());
    }
  }

  // -------------------------------------------------------------------------
  // Homepage content: banners, FAQs
  // -------------------------------------------------------------------------

  static Future<List<Banner>> listBanners() async {
    final rows = await Supa.list(
      'banners',
      params: {'order': 'position.asc'},
      limit: 100,
    );
    return rows.map(Banner.fromJson).toList();
  }

  static Future<Banner> saveBanner(Banner banner) async {
    if (banner.id == null) {
      final saved = await Supa.insert('banners', banner.toJson());
      return Banner.fromJson(saved);
    }
    final saved =
        await Supa.update('banners', 'id', banner.id!, banner.toJson());
    return Banner.fromJson(saved);
  }

  static Future<void> deleteBanner(int id) async {
    await Supa.delete('banners', 'id', id);
  }

  static Future<void> setBannerVisible(int id, bool visible) async {
    await Supa.update('banners', 'id', id, {'visible': visible});
  }

  static Future<List<Faq>> listFaqs() async {
    final rows = await Supa.list(
      'faqs',
      params: {'order': 'position.asc'},
      limit: 100,
    );
    return rows.map(Faq.fromJson).toList();
  }

  static Future<Faq> saveFaq(Faq faq) async {
    if (faq.id == null) {
      final saved = await Supa.insert('faqs', faq.toJson());
      return Faq.fromJson(saved);
    }
    final saved =
        await Supa.update('faqs', 'id', faq.id!, faq.toJson());
    return Faq.fromJson(saved);
  }

  static Future<void> deleteFaq(int id) async {
    await Supa.delete('faqs', 'id', id);
  }

  static Future<void> setFaqVisible(int id, bool visible) async {
    await Supa.update('faqs', 'id', id, {'visible': visible});
  }

  static Future<List<HomepageContent>> listHomepageContent() async {
    final rows = await Supa.list(
      'homepage_content',
      params: {'order': 'position.asc'},
      limit: 100,
    );
    return rows.map(HomepageContent.fromJson).toList();
  }

  // -------------------------------------------------------------------------
  // Reviews & questions
  // -------------------------------------------------------------------------

  static Future<List<Review>> listReviews({String? status}) async {
    final params = <String, String>{'order': 'created_at.desc'};
    if (status != null && status.isNotEmpty) {
      params['status'] = 'eq.$status';
    }
    final rows = await Supa.list('reviews', params: params, limit: 300);
    final reviews = rows.map(Review.fromJson).toList();
    final products = await listProducts();
    final byId = {for (final p in products) p.id: p};
    for (final r in reviews) {
      final p = byId[r.productId];
      r.productName = p?.nameEn ?? 'Product ${r.productId}';
      r.productImage = p?.image ?? '';
    }
    return reviews;
  }

  static Future<void> updateReview(
    int id, {
    String? status,
    String? reply,
  }) async {
    final body = <String, dynamic>{};
    if (status != null) body['status'] = status;
    if (reply != null) body['reply'] = reply;
    await Supa.update('reviews', 'id', id, body);
  }

  static Future<void> deleteReview(int id) async {
    await Supa.delete('reviews', 'id', id);
  }

  /// Approving a review recomputes the product's real average rating
  /// from approved reviews only (web admin rule).
  static Future<void> recomputeProductRating(int productId) async {
    final approved = await Supa.list(
      'reviews',
      select: 'rating',
      params: {
        'product_id': 'eq.$productId',
        'status': 'eq.approved',
      },
      limit: 1000,
    );
    if (approved.isEmpty) {
      await Supa.update('products', 'id', productId,
          {'rating': 0, 'review_count': 0});
      return;
    }
    final sum = approved.fold<int>(
        0, (a, r) => a + (r['rating'] as num).toInt());
    final avg = sum / approved.length;
    await Supa.update('products', 'id', productId, {
      'rating': double.parse(avg.toStringAsFixed(1)),
      'review_count': approved.length,
    });
  }

  static Future<List<Question>> listQuestions({String? status}) async {
    final params = <String, String>{'order': 'created_at.desc'};
    if (status != null && status.isNotEmpty) {
      params['status'] = 'eq.$status';
    }
    final rows = await Supa.list('questions', params: params, limit: 300);
    final questions = rows.map(Question.fromJson).toList();
    final products = await listProducts();
    final byId = {for (final p in products) p.id: p};
    for (final q in questions) {
      q.productName = byId[q.productId]?.nameEn ?? 'Product ${q.productId}';
    }
    return questions;
  }

  static Future<void> updateQuestion(
    int id, {
    String? status,
    String? answer,
  }) async {
    final body = <String, dynamic>{};
    if (status != null) body['status'] = status;
    if (answer != null) body['answer'] = answer;
    await Supa.update('questions', 'id', id, body);
  }

  // -------------------------------------------------------------------------
  // Expenses
  // -------------------------------------------------------------------------

  static Future<List<Expense>> listExpenses() async {
    final rows = await Supa.list(
      'expenses',
      params: {'order': 'date.desc'},
      limit: 300,
    );
    return rows.map(Expense.fromJson).toList();
  }

  static Future<Expense> saveExpense(Expense expense) async {
    final saved = await Supa.insert('expenses', expense.toJson());
    return Expense.fromJson(saved);
  }

  static Future<void> deleteExpense(int id) async {
    await Supa.delete('expenses', 'id', id);
  }

  // -------------------------------------------------------------------------
  // Notifications
  // -------------------------------------------------------------------------

  static Future<List<NotificationItem>> listNotifications() async {
    final rows = await Supa.list(
      'notifications',
      params: {'order': 'created_at.desc'},
      limit: 200,
    );
    return rows.map(NotificationItem.fromJson).toList();
  }

  static Future<int> unreadNotificationCount() async {
    final rows = await Supa.list(
      'notifications',
      select: 'id',
      params: {'read': 'eq.false'},
      limit: 500,
    );
    return rows.length;
  }

  static Future<void> markNotificationRead(int id) async {
    await Supa.update('notifications', 'id', id, {'read': true});
  }

  static Future<void> markAllNotificationsRead() async {
    final rows = await Supa.list(
      'notifications',
      select: 'id',
      params: {'read': 'eq.false'},
      limit: 500,
    );
    for (final r in rows) {
      await Supa.update(
          'notifications', 'id', (r['id'] as num).toInt(), {'read': true});
    }
  }

  // -------------------------------------------------------------------------
  // Live chat
  // -------------------------------------------------------------------------

  static Future<List<ChatThread>> listChatThreads() async {
    final rows = await Supa.list(
      'chat_threads',
      params: {'order': 'updated_at.desc'},
      limit: 200,
    );
    return rows.map(ChatThread.fromJson).toList();
  }

  static Future<List<ChatMessage>> getChatMessages(int threadId) async {
    final rows = await Supa.list(
      'chat_messages',
      params: {'thread_id': 'eq.$threadId', 'order': 'created_at.asc'},
      limit: 500,
    );
    return rows.map(ChatMessage.fromJson).toList();
  }

  /// Sends an admin reply and clears the thread's unread count.
  static Future<void> sendChatReply(int threadId, String body) async {
    await Supa.insert('chat_messages', {
      'thread_id': threadId,
      'sender': 'admin',
      'body': body,
    });
    await Supa.update('chat_threads', 'id', threadId, {
      'unread': 0,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  // -------------------------------------------------------------------------
  // Engagement
  // -------------------------------------------------------------------------

  static Future<List<StockAlert>> listStockAlerts() async {
    final rows = await Supa.list(
      'stock_alerts',
      params: {'order': 'created_at.desc'},
      limit: 200,
    );
    final alerts = rows.map(StockAlert.fromJson).toList();
    final products = await listProducts();
    final byId = {for (final p in products) p.id: p};
    for (final a in alerts) {
      a.productName = byId[a.productId]?.nameEn ?? 'Product ${a.productId}';
      a.productStock = byId[a.productId]?.stock ?? 0;
    }
    return alerts;
  }

  static Future<void> markStockAlertNotified(int id) async {
    await Supa.update('stock_alerts', 'id', id, {'notified': true});
  }

  static Future<List<AbandonedCart>> listAbandonedCarts() async {
    final rows = await Supa.list(
      'carts',
      params: {'order': 'last_active.desc'},
      limit: 200,
    );
    return rows.map(AbandonedCart.fromJson).toList();
  }

  static Future<void> markCartReminded(int id) async {
    await Supa.update('carts', 'id', id, {'reminded': true});
  }

  static Future<List<Customer>> listLoyaltyCustomers() async {
    final rows = await Supa.list(
      'customers',
      params: {'order': 'points.desc'},
      limit: 100,
    );
    return rows
        .map(Customer.fromJson)
        .where((c) => c.points > 0 || c.referralCode.isNotEmpty)
        .toList();
  }

  static Future<List<RecentlyViewed>> listRecentlyViewed() async {
    final rows = await Supa.list(
      'recently_viewed',
      params: {'order': 'viewed_at.desc'},
      limit: 100,
    );
    final items = rows.map(RecentlyViewed.fromJson).toList();
    final products = await listProducts();
    final byId = {for (final p in products) p.id: p};
    for (final v in items) {
      v.productName = byId[v.productId]?.nameEn ?? 'Product ${v.productId}';
      v.productImage = byId[v.productId]?.image ?? '';
    }
    return items;
  }

  // -------------------------------------------------------------------------
  // Admin users
  // -------------------------------------------------------------------------

  static Future<List<AdminUser>> listAdminUsers() async {
    final rows = await Supa.list('admin_users', limit: 100);
    return rows.map(AdminUser.fromJson).toList();
  }

  static Future<AdminUser> saveAdminUser(AdminUser user) async {
    if (user.id == null) {
      final saved = await Supa.insert('admin_users', user.toJson());
      return AdminUser.fromJson(saved);
    }
    final saved = await Supa.update(
        'admin_users', 'id', user.id!, user.toJson());
    return AdminUser.fromJson(saved);
  }

  static Future<void> deleteAdminUser(int id) async {
    await Supa.delete('admin_users', 'id', id);
  }

  // -------------------------------------------------------------------------
  // Dashboard
  // -------------------------------------------------------------------------

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static Future<DashboardData> getDashboard(String range) async {
    final now = DateTime.now();
    final settings = await getSettings();
    final lowThreshold = settings.getInt('low_stock_threshold');

    final orderRows = await Supa.list(
      'orders',
      params: {'order': 'created_at.desc'},
      limit: 1000,
    );
    final orders = orderRows.map(Order.fromJson).toList();
    final itemRows = await Supa.list('order_items', limit: 5000);
    final items = itemRows.map(OrderItem.fromJson).toList();
    final products = await listProducts();
    final categories = await listCategories();
    final payments = await listPayments();

    bool isLive(Order o) => o.status != 'cancelled';
    final today = orders.where((o) {
      final d = o.createdAt;
      return d != null && _sameDay(d, now);
    }).toList();
    final yesterday = orders.where((o) {
      final d = o.createdAt;
      return d != null &&
          _sameDay(d, now.subtract(const Duration(days: 1)));
    }).toList();
    final todayRevenue = today
        .where(isLive)
        .fold<int>(0, (a, o) => a + o.total);
    final yesterdayRevenue = yesterday
        .where(isLive)
        .fold<int>(0, (a, o) => a + o.total);
    final changePct = yesterdayRevenue == 0
        ? (todayRevenue > 0 ? 100 : 0)
        : ((todayRevenue - yesterdayRevenue) / yesterdayRevenue * 100)
            .roundToDouble();

    final pending =
        orders.where((o) => o.status == 'pending').length;
    final lowStock =
        products.where((p) => p.stock <= lowThreshold).toList();

    // Chart: day -> last 14 days, week -> last 8 weeks, month -> last 6 months.
    final chart = <ChartPoint>[];
    if (range == 'week') {
      for (var w = 7; w >= 0; w--) {
        final start = now.subtract(Duration(days: now.weekday - 1 + w * 7));
        final end = start.add(const Duration(days: 7));
        final inWeek = orders.where((o) {
          final d = o.createdAt;
          return d != null &&
              !d.isBefore(start) &&
              d.isBefore(end) &&
              isLive(o);
        }).toList();
        chart.add(ChartPoint(
          'W${8 - w}',
          inWeek.fold<int>(0, (a, o) => a + o.total),
          inWeek.length,
        ));
      }
    } else if (range == 'month') {
      for (var m = 5; m >= 0; m--) {
        final monthStart = DateTime(now.year, now.month - m, 1);
        final nextMonth = DateTime(now.year, now.month - m + 1, 1);
        final inMonth = orders.where((o) {
          final d = o.createdAt;
          return d != null &&
              !d.isBefore(monthStart) &&
              d.isBefore(nextMonth) &&
              isLive(o);
        }).toList();
        chart.add(ChartPoint(
          '${monthStart.month}/${monthStart.year % 100}',
          inMonth.fold<int>(0, (a, o) => a + o.total),
          inMonth.length,
        ));
      }
    } else {
      for (var d = 13; d >= 0; d--) {
        final day = now.subtract(Duration(days: d));
        final inDay = orders.where((o) {
          final c = o.createdAt;
          return c != null && _sameDay(c, day) && isLive(o);
        }).toList();
        chart.add(ChartPoint(
          '${day.day}/${day.month}',
          inDay.fold<int>(0, (a, o) => a + o.total),
          inDay.length,
        ));
      }
    }

    // Pipeline counts.
    final pipeline = <String, int>{
      for (final s in [
        'pending',
        'confirmed',
        'processing',
        'shipped',
        'delivered',
        'cancelled',
        'returned'
      ])
        s: orders.where((o) => o.status == s).length,
    };

    // Best sellers: revenue from order_items, never from products.sold.
    final byProduct = <int, (int, int)>{}; // id -> (qty, revenue)
    for (final item in items) {
      final pid = item.productId;
      if (pid == null) continue;
      final cur = byProduct[pid] ?? (0, 0);
      byProduct[pid] = (cur.$1 + item.qty, cur.$2 + item.lineTotal);
    }
    final productById = {for (final p in products) p.id: p};
    final bestSellers = byProduct.entries
        .map((e) => BestSeller(
              e.key,
              productById[e.key]?.nameEn ?? 'Product ${e.key}',
              productById[e.key]?.image ?? '',
              e.value.$1,
              e.value.$2,
            ))
        .toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue));
    final topSellers = bestSellers.take(5).toList();

    // Sales by category.
    final catRevenue = <String, (int, int)>{};
    for (final item in items) {
      final pid = item.productId;
      if (pid == null) continue;
      final cat = productById[pid]?.category ?? 'Other';
      final cur = catRevenue[cat] ?? (0, 0);
      catRevenue[cat] = (cur.$1 + item.lineTotal, cur.$2 + item.qty);
    }
    final categorySales = catRevenue.entries
        .map((e) => CategorySale(e.key, e.value.$1, e.value.$2))
        .toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue));
    final categoryBySlug = {for (final c in categories) c.slug: c};
    final namedCategorySales = categorySales
        .map((c) => CategorySale(
            categoryBySlug[c.category]?.nameEn ?? c.category,
            c.revenue,
            c.orders))
        .toList();

    // Payments breakdown by method.
    final methodStats = <String, (int, int, int)>{};
    for (final p in payments) {
      final cur = methodStats[p.method] ?? (0, 0, 0);
      methodStats[p.method] = (
        cur.$1 + (p.status == 'paid' ? p.amount : 0),
        cur.$2 + 1,
        cur.$3 + (p.status == 'unpaid' ? p.amount : 0),
      );
    }
    final paymentBreakdown = methodStats.entries
        .map((e) => PaymentMethodStat(e.key, e.value.$1, e.value.$2, e.value.$3))
        .toList()
      ..sort((a, b) => b.paid.compareTo(a.paid));

    return DashboardData(
      ordersToday: today.length,
      ordersChangePct: changePct.toDouble(),
      revenueToday: todayRevenue,
      pendingCount: pending,
      lowStockCount: lowStock.length,
      lowStockItems: lowStock,
      chart: chart,
      pipeline: pipeline,
      bestSellers: topSellers,
      categorySales: namedCategorySales,
      paymentBreakdown: paymentBreakdown,
      recentOrders: orders.take(5).toList(),
    );
  }

  // -------------------------------------------------------------------------
  // Sitemap (Settings tool): XML built locally from the shop domain +
  // /product/<slug> for every catalog product.
  // -------------------------------------------------------------------------

  static String buildSitemap(List<Product> products) {
    final buf = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln(
          '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">')
      ..writeln('  <url><loc>https://primeheaven.site/</loc></url>');
    for (final p in products) {
      if (p.status != 'active') continue;
      buf.writeln(
          '  <url><loc>https://primeheaven.site/product/${p.slug}</loc></url>');
    }
    buf.writeln('</urlset>');
    return buf.toString();
  }
}
