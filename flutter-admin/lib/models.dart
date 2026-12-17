// Prime Heaven Admin — data models.
//
// Field names match the Supabase schema exactly (schema.sql): same tables,
// same snake_case columns, same value lists. Money is integer taka (BDT).
// `fromJson` is defensive: PostgREST returns numbers as int or double and
// dates as ISO strings; missing keys fall back to safe defaults so one
// odd row never breaks a whole list.

int _asInt(dynamic v, [int fallback = 0]) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? fallback;
}

double _asDouble(dynamic v, [double fallback = 0]) {
  if (v == null) return fallback;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? fallback;
}

String _asString(dynamic v, [String fallback = '']) {
  if (v == null) return fallback;
  return v.toString();
}

bool _asBool(dynamic v, [bool fallback = false]) {
  if (v == null) return fallback;
  if (v is bool) return v;
  if (v is num) return v != 0;
  final s = v.toString().toLowerCase();
  return s == 'true' || s == 't' || s == '1';
}

DateTime? _asDate(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  return DateTime.tryParse(v.toString());
}

List<T> _asList<T>(dynamic v, T Function(dynamic) f) {
  if (v is List) return v.map(f).toList();
  return <T>[];
}

Map<String, dynamic> _asMap(dynamic v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return Map<String, dynamic>.from(v);
  return <String, dynamic>{};
}

// ---------------------------------------------------------------------------
// Catalog
// ---------------------------------------------------------------------------

class Category {
  final int id;
  final String slug;
  final String nameEn;
  final String nameBn;
  final String image;
  final int? parentId;
  final int imageRadius;
  final int position;
  bool visible;
  int productCount = 0; // filled client-side, not a DB column

  Category({
    required this.id,
    required this.slug,
    required this.nameEn,
    required this.nameBn,
    this.image = '',
    this.parentId,
    this.imageRadius = 50,
    this.position = 0,
    this.visible = true,
  });

  factory Category.fromJson(Map<String, dynamic> j) => Category(
        id: _asInt(j['id']),
        slug: _asString(j['slug']),
        nameEn: _asString(j['name_en']),
        nameBn: _asString(j['name_bn']),
        image: _asString(j['image']),
        parentId: j['parent_id'] == null ? null : _asInt(j['parent_id']),
        imageRadius: j['image_radius'] == null
            ? 50
            : _asInt(j['image_radius']).clamp(0, 50),
        position: _asInt(j['position']),
        visible: _asBool(j['visible'], true),
      );

  Map<String, dynamic> toJson() => {
        'slug': slug,
        'name_en': nameEn,
        'name_bn': nameBn,
        'image': image,
        'parent_id': parentId,
        'image_radius': imageRadius,
        'position': position,
        'visible': visible,
      };
}

class ProductVariant {
  final int? id;
  final int productId;
  final String kind; // 'size' | 'colour'
  final String label;
  final int extraPrice;
  final int stock;
  final int position;

  ProductVariant({
    this.id,
    required this.productId,
    required this.kind,
    required this.label,
    this.extraPrice = 0,
    this.stock = 0,
    this.position = 0,
  });

  factory ProductVariant.fromJson(Map<String, dynamic> j) => ProductVariant(
        id: j['id'] == null ? null : _asInt(j['id']),
        productId: _asInt(j['product_id']),
        kind: _asString(j['kind']),
        label: _asString(j['label']),
        extraPrice: _asInt(j['extra_price']),
        stock: _asInt(j['stock']),
        position: _asInt(j['position']),
      );

  Map<String, dynamic> toJson() => {
        'product_id': productId,
        'kind': kind,
        'label': label,
        'extra_price': extraPrice,
        'stock': stock,
        'position': position,
      };
}

class Product {
  final int id;
  final String nameEn;
  final String nameBn;
  final String category;
  final int price;
  final int oldPrice;
  final int discountPct; // GENERATED in the DB — never insert/update it
  final int stock;
  final int soldCount; // counted from real orders — never hand-edited
  final double rating;
  final int reviewCount;
  final String sku;
  final String status; // active | hidden | out_of_stock
  final bool sizeGuideOn;
  final bool sizeGuide;
  final String description;
  final String image;
  final String videoUrl;
  final List<String> gallery;
  final List<Map<String, dynamic>> colors;
  final List<String> sizes;
  final Map<String, dynamic> sizeDeltas;
  final Map<String, dynamic> colorStock;
  final List<List<String>> specs;
  final String material;
  final String occasion;
  final String slug;
  final String metaTitle;
  final String metaDescription;
  List<ProductVariant> variants = const [];

  Product({
    required this.id,
    required this.nameEn,
    this.nameBn = '',
    required this.category,
    required this.price,
    this.oldPrice = 0,
    this.discountPct = 0,
    this.stock = 0,
    this.soldCount = 0,
    this.rating = 0,
    this.reviewCount = 0,
    required this.sku,
    this.status = 'active',
    this.sizeGuideOn = false,
    this.sizeGuide = false,
    this.description = '',
    this.image = '',
    this.videoUrl = '',
    this.gallery = const [],
    this.colors = const [],
    this.sizes = const [],
    this.sizeDeltas = const {},
    this.colorStock = const {},
    this.specs = const [],
    this.material = '',
    this.occasion = '',
    required this.slug,
    this.metaTitle = '',
    this.metaDescription = '',
  });

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        id: _asInt(j['id']),
        nameEn: _asString(j['name_en']),
        nameBn: _asString(j['name_bn']),
        category: _asString(j['category']),
        price: _asInt(j['price']),
        oldPrice: _asInt(j['old_price']),
        discountPct: _asInt(j['discount_pct']),
        stock: _asInt(j['stock']),
        soldCount: _asInt(j['sold_count']),
        rating: _asDouble(j['rating']),
        reviewCount: _asInt(j['review_count']),
        sku: _asString(j['sku']),
        status: _asString(j['status'], 'active'),
        sizeGuideOn: _asBool(j['size_guide_on']),
        sizeGuide: _asBool(j['size_guide_on']),
        description: _asString(j['description']),
        image: _asString(j['image']),
        videoUrl: _asString(j['video_url']),
        gallery: _asList<String>(j['gallery'], (e) => e.toString()),
        colors: _asList<Map<String, dynamic>>(j['colors'], _asMap),
        sizes: _asList<String>(j['sizes'], (e) => e.toString()),
        sizeDeltas: _asMap(j['size_deltas']),
        colorStock: _asMap(j['color_stock']),
        specs: _asList<List<String>>(j['specs'],
            (e) => _asList<String>(e, (x) => x.toString())),
        material: _asString(j['material']),
        occasion: _asString(j['occasion']),
        slug: _asString(j['slug']),
        metaTitle: _asString(j['meta_title']),
        metaDescription: _asString(j['meta_description']),
      );

  /// Everything except the DB-generated / server-maintained columns.
  Map<String, dynamic> toJson() => {
        'id': id,
        'name_en': nameEn,
        'name_bn': nameBn,
        'category': category,
        'price': price,
        'old_price': oldPrice,
        'stock': stock,
        'sku': sku,
        'status': status,
        'size_guide_on': sizeGuide,
        'description': description,
        'image': image,
        'video_url': videoUrl,
        'gallery': gallery,
        'colors': colors,
        'sizes': sizes,
        'size_deltas': sizeDeltas,
        'color_stock': colorStock,
        'specs': specs,
        'material': material,
        'occasion': occasion,
        'slug': slug,
        'meta_title': metaTitle,
        'meta_description': metaDescription,
      };
}

// ---------------------------------------------------------------------------
// Customers
// ---------------------------------------------------------------------------

class Customer {
  final int id;
  final String name;
  final String phone;
  final String address;
  final String area;
  final String zone;
  final int points;
  final String referralCode;
  final String referredBy;
  final bool hasAccount;
  final int totalSpent;
  final int orderCount;
  final DateTime? createdAt;

  Customer({
    required this.id,
    required this.name,
    required this.phone,
    this.address = '',
    this.area = '',
    this.zone = 'dhaka',
    this.points = 0,
    this.referralCode = '',
    this.referredBy = '',
    this.hasAccount = false,
    this.totalSpent = 0,
    this.orderCount = 0,
    this.createdAt,
  });

  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
        id: _asInt(j['id']),
        name: _asString(j['name']),
        phone: _asString(j['phone']),
        address: _asString(j['address']),
        area: _asString(j['area']),
        zone: _asString(j['zone'], 'dhaka'),
        points: _asInt(j['points']),
        referralCode: _asString(j['referral_code']),
        referredBy: _asString(j['referred_by']),
        hasAccount: _asBool(j['has_account']),
        totalSpent: _asInt(j['total_spent']),
        orderCount: _asInt(j['order_count']),
        createdAt: _asDate(j['created_at']),
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'phone': phone,
        'address': address,
        'area': area,
        'zone': zone,
        'points': points,
      };
}

// ---------------------------------------------------------------------------
// Orders
// ---------------------------------------------------------------------------

class OrderItem {
  final int? id;
  final int orderId;
  final int? productId;
  final String name;
  final String image;
  final String variant;
  final int qty;
  final int price;

  OrderItem({
    this.id,
    required this.orderId,
    this.productId,
    required this.name,
    this.image = '',
    this.variant = '',
    this.qty = 1,
    this.price = 0,
  });

  factory OrderItem.fromJson(Map<String, dynamic> j) => OrderItem(
        id: j['id'] == null ? null : _asInt(j['id']),
        orderId: _asInt(j['order_id']),
        productId: j['product_id'] == null ? null : _asInt(j['product_id']),
        name: _asString(j['name']),
        image: _asString(j['image']),
        variant: _asString(j['variant']),
        qty: _asInt(j['qty'], 1),
        price: _asInt(j['price']),
      );

  int get lineTotal => qty * price;
}

class Order {
  final int id;
  final String number;
  final String trackingId;
  final int? customerId;
  final String customerName;
  final String phone;
  final String address;
  final String area;
  final String zone;
  final String paymentMethod; // cod | bkash | nagad | rocket | bank
  final String paymentStatus; // unpaid | paid
  final String trxId;
  final bool phoneVerified;
  final String status; // pending | confirmed | processing | shipped |
  // delivered | cancelled | returned
  final int subtotal;
  final int discount;
  final int deliveryCharge;
  final int total;
  final String couponCode;
  final String internalNote;
  final String courier;
  final String courierTrackingNo;
  final String refundStatus; // none | pending | refunded
  final int refundAmount;
  final String refundMethod;
  final String source;
  final DateTime? createdAt;
  List<OrderItem> items = const [];

  Order({
    required this.id,
    required this.number,
    required this.trackingId,
    this.customerId,
    required this.customerName,
    required this.phone,
    this.address = '',
    this.area = '',
    this.zone = 'dhaka',
    this.paymentMethod = 'cod',
    this.paymentStatus = 'unpaid',
    this.trxId = '',
    this.phoneVerified = false,
    this.status = 'pending',
    this.subtotal = 0,
    this.discount = 0,
    this.deliveryCharge = 0,
    this.total = 0,
    this.couponCode = '',
    this.internalNote = '',
    this.courier = '',
    this.courierTrackingNo = '',
    this.refundStatus = 'none',
    this.refundAmount = 0,
    this.refundMethod = '',
    this.source = 'storefront',
    this.createdAt,
  });

  factory Order.fromJson(Map<String, dynamic> j) => Order(
        id: _asInt(j['id']),
        number: _asString(j['number']),
        trackingId: _asString(j['tracking_id']),
        customerId:
            j['customer_id'] == null ? null : _asInt(j['customer_id']),
        customerName: _asString(j['customer_name']),
        phone: _asString(j['phone']),
        address: _asString(j['address']),
        area: _asString(j['area']),
        zone: _asString(j['zone'], 'dhaka'),
        paymentMethod: _asString(j['payment_method'], 'cod'),
        paymentStatus: _asString(j['payment_status'], 'unpaid'),
        trxId: _asString(j['trx_id']),
        phoneVerified: _asBool(j['phone_verified']),
        status: _asString(j['status'], 'pending'),
        subtotal: _asInt(j['subtotal']),
        discount: _asInt(j['discount']),
        deliveryCharge: _asInt(j['delivery_charge']),
        total: _asInt(j['total']),
        couponCode: _asString(j['coupon_code']),
        internalNote: _asString(j['internal_note']),
        courier: _asString(j['courier']),
        courierTrackingNo: _asString(j['courier_tracking_no']),
        refundStatus: _asString(j['refund_status'], 'none'),
        refundAmount: _asInt(j['refund_amount']),
        refundMethod: _asString(j['refund_method']),
        source: _asString(j['source'], 'storefront'),
        createdAt: _asDate(j['created_at']),
      );
}

class Payment {
  final int id;
  final int orderId;
  final String method;
  final String status; // unpaid | paid
  final String trxId;
  final int amount;
  final DateTime? verifiedAt;
  final DateTime? createdAt;
  // Embedded order (PostgREST select=*,orders(...)).
  Map<String, dynamic> order = const {};

  Payment({
    required this.id,
    required this.orderId,
    required this.method,
    this.status = 'unpaid',
    this.trxId = '',
    this.amount = 0,
    this.verifiedAt,
    this.createdAt,
  });

  factory Payment.fromJson(Map<String, dynamic> j) {
    final p = Payment(
      id: _asInt(j['id']),
      orderId: _asInt(j['order_id']),
      method: _asString(j['method']),
      status: _asString(j['status'], 'unpaid'),
      trxId: _asString(j['trx_id']),
      amount: _asInt(j['amount']),
      verifiedAt: _asDate(j['verified_at']),
      createdAt: _asDate(j['created_at']),
    );
    p.order = _asMap(j['orders']);
    return p;
  }
}

// ---------------------------------------------------------------------------
// Money: coupons, delivery, bundles, flash sales, expenses
// ---------------------------------------------------------------------------

class Coupon {
  final int? id;
  final String code;
  final String type; // pct | fixed | ship
  final int value;
  final int minOrder;
  final String? expiry; // date, null = no expiry
  final int usageLimit; // 0 = unlimited
  final int used;
  final bool firstOrderOnly;
  final bool active;

  Coupon({
    this.id,
    required this.code,
    this.type = 'pct',
    this.value = 0,
    this.minOrder = 0,
    this.expiry,
    this.usageLimit = 0,
    this.used = 0,
    this.firstOrderOnly = false,
    this.active = true,
  });

  factory Coupon.fromJson(Map<String, dynamic> j) => Coupon(
        id: j['id'] == null ? null : _asInt(j['id']),
        code: _asString(j['code']),
        type: _asString(j['type'], 'pct'),
        value: _asInt(j['value']),
        minOrder: _asInt(j['min_order']),
        expiry: j['expiry']?.toString(),
        usageLimit: _asInt(j['usage_limit']),
        used: _asInt(j['used']),
        firstOrderOnly: _asBool(j['first_order_only']),
        active: _asBool(j['active'], true),
      );

  Map<String, dynamic> toJson() => {
        'code': code.toUpperCase(),
        'type': type,
        'value': value,
        'min_order': minOrder,
        'expiry': expiry,
        'usage_limit': usageLimit,
        'first_order_only': firstOrderOnly,
        'active': active,
      };
}

class DeliveryZone {
  final int? id;
  final String zone; // dhaka | outside
  final int charge;
  final String timeText;
  final int freeThreshold;

  const DeliveryZone({
    this.id,
    required this.zone,
    required this.charge,
    this.timeText = '',
    this.freeThreshold = 2000,
  });

  factory DeliveryZone.fromJson(Map<String, dynamic> j) => DeliveryZone(
        id: j['id'] == null ? null : _asInt(j['id']),
        zone: _asString(j['zone']),
        charge: _asInt(j['charge']),
        timeText: _asString(j['time_text']),
        freeThreshold: _asInt(j['free_threshold'], 2000),
      );

  Map<String, dynamic> toJson() => {
        'zone': zone,
        'charge': charge,
        'time_text': timeText,
        'free_threshold': freeThreshold,
      };
}

class Bundle {
  final int? id;
  final String name;
  final String note;
  final int discountPct; // CAPPED at 10% by the DB CHECK
  final List<int> productIds;
  final bool active;

  Bundle({
    this.id,
    required this.name,
    this.note = '',
    this.discountPct = 10,
    this.productIds = const [],
    this.active = true,
  });

  factory Bundle.fromJson(Map<String, dynamic> j) => Bundle(
        id: j['id'] == null ? null : _asInt(j['id']),
        name: _asString(j['name']),
        note: _asString(j['note']),
        discountPct: _asInt(j['discount_pct'], 10),
        productIds:
            _asList<int>(j['product_ids'], (e) => _asInt(e)),
        active: _asBool(j['active'], true),
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'note': note,
        'discount_pct': discountPct.clamp(0, 10),
        'product_ids': productIds,
        'active': active,
      };
}

class Sale {
  final int? id;
  final String name;
  final String startDate;
  final String endDate;
  final bool active;
  List<SaleItem> items = const [];

  Sale({
    this.id,
    required this.name,
    required this.startDate,
    required this.endDate,
    this.active = true,
  });

  factory Sale.fromJson(Map<String, dynamic> j) => Sale(
        id: j['id'] == null ? null : _asInt(j['id']),
        name: _asString(j['name']),
        startDate: _asString(j['start_date']),
        endDate: _asString(j['end_date']),
        active: _asBool(j['active'], true),
      );
}

class SaleItem {
  final int? id;
  final int saleId;
  final int productId;
  final int salePrice;

  SaleItem({
    this.id,
    required this.saleId,
    required this.productId,
    required this.salePrice,
  });

  factory SaleItem.fromJson(Map<String, dynamic> j) => SaleItem(
        id: j['id'] == null ? null : _asInt(j['id']),
        saleId: _asInt(j['sale_id']),
        productId: _asInt(j['product_id']),
        salePrice: _asInt(j['sale_price']),
      );

  Map<String, dynamic> toJson() => {
        'sale_id': saleId,
        'product_id': productId,
        'sale_price': salePrice,
      };
}

class Expense {
  final int? id;
  final String label;
  final String category; // courier | packaging | ads | rent | salary | other
  final int amount;
  final String date;

  Expense({
    this.id,
    required this.label,
    this.category = 'other',
    this.amount = 0,
    required this.date,
  });

  factory Expense.fromJson(Map<String, dynamic> j) => Expense(
        id: j['id'] == null ? null : _asInt(j['id']),
        label: _asString(j['label']),
        category: _asString(j['category'], 'other'),
        amount: _asInt(j['amount']),
        date: _asString(j['date']),
      );

  Map<String, dynamic> toJson() => {
        'label': label,
        'category': category,
        'amount': amount,
        'date': date,
      };
}

// ---------------------------------------------------------------------------
// Storefront content
// ---------------------------------------------------------------------------

class Banner {
  final int? id;
  final String title;
  final String image;
  final String? linkCategory;
  final String linkUrl;
  final String overlayText;
  final String textPosition;
  final int position;
  final bool visible;

  Banner({
    this.id,
    required this.title,
    this.image = '',
    this.linkCategory,
    this.linkUrl = '',
    this.overlayText = '',
    this.textPosition = 'bottom',
    this.position = 0,
    this.visible = true,
  });

  factory Banner.fromJson(Map<String, dynamic> j) => Banner(
        id: j['id'] == null ? null : _asInt(j['id']),
        title: _asString(j['title']),
        image: _asString(j['image']),
        linkCategory: j['link_category']?.toString(),
        linkUrl: _asString(j['link_url']),
        overlayText: _asString(j['overlay_text']),
        textPosition: _asString(j['text_position'], 'bottom'),
        position: _asInt(j['position']),
        visible: _asBool(j['visible'], true),
      );

  Map<String, dynamic> toJson() => {
        'title': title,
        'image': image,
        'link_category': linkCategory,
        'link_url': linkUrl,
        'overlay_text': overlayText,
        'text_position': textPosition,
        'position': position,
        'visible': visible,
      };
}

class Faq {
  final int? id;
  final String question;
  final String answer;
  final int position;
  final bool visible;

  Faq({
    this.id,
    required this.question,
    this.answer = '',
    this.position = 0,
    this.visible = true,
  });

  factory Faq.fromJson(Map<String, dynamic> j) => Faq(
        id: j['id'] == null ? null : _asInt(j['id']),
        question: _asString(j['question']),
        answer: _asString(j['answer']),
        position: _asInt(j['position']),
        visible: _asBool(j['visible'], true),
      );

  Map<String, dynamic> toJson() => {
        'question': question,
        'answer': answer,
        'position': position,
        'visible': visible,
      };
}

class HomepageContent {
  final int? id;
  final String section; // ticker | promo_welcome | promo_freeship | hero | announcement
  final String title;
  final String body;
  final Map<String, dynamic> content;
  final int position;
  final bool visible;

  HomepageContent({
    this.id,
    required this.section,
    this.title = '',
    this.body = '',
    this.content = const {},
    this.position = 0,
    this.visible = true,
  });

  factory HomepageContent.fromJson(Map<String, dynamic> j) =>
      HomepageContent(
        id: j['id'] == null ? null : _asInt(j['id']),
        section: _asString(j['section']),
        title: _asString(j['title']),
        body: _asString(j['body']),
        content: _asMap(j['content']),
        position: _asInt(j['position']),
        visible: _asBool(j['visible'], true),
      );
}

// ---------------------------------------------------------------------------
// Inbox: reviews, questions, chat, notifications, engagement
// ---------------------------------------------------------------------------

class Review {
  final int? id;
  final int productId;
  final String author;
  final int rating;
  final String body;
  final String status; // pending | approved | rejected
  final String reply;
  final DateTime? createdAt;
  String productName = '';
  String productImage = '';

  Review({
    this.id,
    required this.productId,
    required this.author,
    this.rating = 5,
    this.body = '',
    this.status = 'pending',
    this.reply = '',
    this.createdAt,
  });

  factory Review.fromJson(Map<String, dynamic> j) => Review(
        id: j['id'] == null ? null : _asInt(j['id']),
        productId: _asInt(j['product_id']),
        author: _asString(j['author']),
        rating: _asInt(j['rating'], 5),
        body: _asString(j['body']),
        status: _asString(j['status'], 'pending'),
        reply: _asString(j['reply']),
        createdAt: _asDate(j['created_at']),
      );
}

class Question {
  final int? id;
  final int productId;
  final String author;
  final String question;
  final String answer;
  final String status; // pending | approved | hidden
  final DateTime? createdAt;
  String productName = '';

  Question({
    this.id,
    required this.productId,
    required this.author,
    required this.question,
    this.answer = '',
    this.status = 'pending',
    this.createdAt,
  });

  factory Question.fromJson(Map<String, dynamic> j) => Question(
        id: j['id'] == null ? null : _asInt(j['id']),
        productId: _asInt(j['product_id']),
        author: _asString(j['author']),
        question: _asString(j['question']),
        answer: _asString(j['answer']),
        status: _asString(j['status'], 'pending'),
        createdAt: _asDate(j['created_at']),
      );
}

class ChatThread {
  final int id;
  final String customerName;
  final String phone;
  final String productName;
  final int unread;
  final DateTime? updatedAt;

  ChatThread({
    required this.id,
    required this.customerName,
    this.phone = '',
    this.productName = '',
    this.unread = 0,
    this.updatedAt,
  });

  factory ChatThread.fromJson(Map<String, dynamic> j) => ChatThread(
        id: _asInt(j['id']),
        customerName: _asString(j['customer_name']),
        phone: _asString(j['phone']),
        productName: _asString(j['product_name']),
        unread: _asInt(j['unread']),
        updatedAt: _asDate(j['updated_at']),
      );
}

class ChatMessage {
  final int? id;
  final int threadId;
  final String sender; // customer | admin
  final String body;
  final DateTime? createdAt;

  ChatMessage({
    this.id,
    required this.threadId,
    required this.sender,
    required this.body,
    this.createdAt,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id: j['id'] == null ? null : _asInt(j['id']),
        threadId: _asInt(j['thread_id']),
        sender: _asString(j['sender']),
        body: _asString(j['body']),
        createdAt: _asDate(j['created_at']),
      );

  Map<String, dynamic> toJson() => {
        'thread_id': threadId,
        'sender': sender,
        'body': body,
      };
}

class NotificationItem {
  final int id;
  final String kind; // order | stock | review | question | system
  final String title;
  final String body;
  final bool read;
  final DateTime? createdAt;

  NotificationItem({
    required this.id,
    this.kind = 'system',
    required this.title,
    this.body = '',
    this.read = false,
    this.createdAt,
  });

  factory NotificationItem.fromJson(Map<String, dynamic> j) =>
      NotificationItem(
        id: _asInt(j['id']),
        kind: _asString(j['kind'], 'system'),
        title: _asString(j['title']),
        body: _asString(j['body']),
        read: _asBool(j['read']),
        createdAt: _asDate(j['created_at']),
      );
}

class StockAlert {
  final int id;
  final int productId;
  final String customerName;
  final String phone;
  final bool notified;
  final DateTime? createdAt;
  String productName = '';
  int productStock = 0;

  StockAlert({
    required this.id,
    required this.productId,
    required this.customerName,
    this.phone = '',
    this.notified = false,
    this.createdAt,
  });

  factory StockAlert.fromJson(Map<String, dynamic> j) => StockAlert(
        id: _asInt(j['id']),
        productId: _asInt(j['product_id']),
        customerName: _asString(j['customer_name']),
        phone: _asString(j['phone']),
        notified: _asBool(j['notified']),
        createdAt: _asDate(j['created_at']),
      );
}

class AbandonedCart {
  final int id;
  final String customerName;
  final String phone;
  final List<Map<String, dynamic>> items;
  final int total;
  final String lastActive;
  final bool reminded;

  AbandonedCart({
    required this.id,
    required this.customerName,
    this.phone = '',
    this.items = const [],
    this.total = 0,
    this.lastActive = '',
    this.reminded = false,
  });

  factory AbandonedCart.fromJson(Map<String, dynamic> j) => AbandonedCart(
        id: _asInt(j['id']),
        customerName: _asString(j['customer_name']),
        phone: _asString(j['phone']),
        items: _asList<Map<String, dynamic>>(j['items'], _asMap),
        total: _asInt(j['total']),
        lastActive: _asString(j['last_active']),
        reminded: _asBool(j['reminded']),
      );
}

class RecentlyViewed {
  final int id;
  final int productId;
  final String viewerName;
  final DateTime? viewedAt;
  String productName = '';
  String productImage = '';

  RecentlyViewed({
    required this.id,
    required this.productId,
    this.viewerName = '',
    this.viewedAt,
  });

  factory RecentlyViewed.fromJson(Map<String, dynamic> j) => RecentlyViewed(
        id: _asInt(j['id']),
        productId: _asInt(j['product_id']),
        viewerName: _asString(j['viewer_name']),
        viewedAt: _asDate(j['viewed_at']),
      );
}

// ---------------------------------------------------------------------------
// Admin
// ---------------------------------------------------------------------------

class AdminUser {
  final int? id;
  final String? authUserId;
  final String name;
  final String email;
  final String role; // owner | staff
  final bool active;

  AdminUser({
    this.id,
    this.authUserId,
    required this.name,
    required this.email,
    this.role = 'staff',
    this.active = true,
  });

  factory AdminUser.fromJson(Map<String, dynamic> j) => AdminUser(
        id: j['id'] == null ? null : _asInt(j['id']),
        authUserId: j['auth_user_id']?.toString(),
        name: _asString(j['name']),
        email: _asString(j['email']),
        role: _asString(j['role'], 'staff'),
        active: _asBool(j['active'], true),
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'email': email,
        'role': role,
        'active': active,
      };
}

/// Settings are key/value rows (settings table). Defaults mirror the web
/// admin's supabase.ts fallbacks — used when a key has no row yet.
class AppSettings {
  static const Map<String, String> defaults = {
    'store_name': 'Prime Heaven',
    'store_tagline': 'PARTNER OF YOUR SWEET MOMENTS',
    'store_logo_url': '',
    'store_logo_path': '',
    'theme_colors': '',
    'call_number': '+8809658959694',
    'whatsapp_number': '+8801331170211',
    'email': 'primeheavencollections@gmail.com',
    'support_time': '10am–8pm',
    'store_address': 'Mymensingh, Bangladesh',
    'delivery_dhaka_charge': '60',
    'delivery_dhaka_time': '24–48 hours',
    'delivery_outside_charge': '120',
    'delivery_outside_time': '2–3 days',
    'delivery_free_over': '2000',
    'ticker_text': 'ঘোষণা',
    'hero_slide_seconds': '4.5',
    'payment_strip_text': '',
    'promo_one_title': '',
    'promo_one_body': '',
    'promo_two_title': '',
    'promo_two_body': '',
    'notify_new_order': 'true',
    'notify_low_stock': 'true',
    'notify_sms_customer': 'false',
    'low_stock_threshold': '5',
    'meta_pixel_id': '',
    'ga4_id': '',
  };

  final Map<String, String> values;
  AppSettings(this.values);

  String get(String key) => values[key] ?? defaults[key] ?? '';
  bool getBool(String key) =>
      (values[key] ?? defaults[key] ?? 'false').toLowerCase() == 'true';
  int getInt(String key) =>
      int.tryParse(values[key] ?? defaults[key] ?? '0') ?? 0;
  double getDouble(String key) =>
      double.tryParse(values[key] ?? defaults[key] ?? '0') ?? 0;
}
