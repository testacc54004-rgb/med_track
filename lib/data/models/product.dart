class Product {
  final String id;
  final String? companyId;
  final String? companyName;
  final String name;
  final String unit;
  final String measure;
  final String? measureQty;
  final int pricePaise;
  final int stockQty;
  final int lowStockThreshold;
  final bool trackStock;
  final String? barcode;
  final String? imageBase64;
  final String dateSystem;
  final String? mfgDate;
  final String? expiryDate;
  final String? remark;
  final String? rack;
  final String? col;
  final String? visualHash;
  final String? keywords;
  final bool isGlobal;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const Product({
    required this.id,
    this.companyId,
    this.companyName,
    required this.name,
    required this.unit,
    this.measure = 'box',
    this.measureQty,
    required this.pricePaise,
    required this.stockQty,
    required this.lowStockThreshold,
    required this.trackStock,
    this.barcode,
    this.imageBase64,
    this.dateSystem = 'AD',
    this.mfgDate,
    this.expiryDate,
    this.remark,
    this.rack,
    this.col,
    this.visualHash,
    this.keywords,
    this.isGlobal = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  bool get isLowStock => trackStock && stockQty <= lowStockThreshold;

  String get measureLabel {
    final q = measureQty?.trim();
    if (q != null && q.isNotEmpty) return '$q $measure';
    return measure;
  }

  factory Product.fromMap(Map<String, dynamic> m) => Product(
        id: m['id'] as String,
        companyId: m['company_id'] as String?,
        companyName: m['company_name'] as String?,
        name: m['name'] as String,
        unit: m['unit'] as String,
        measure: (m['measure'] ?? 'box') as String,
        measureQty: m['measure_qty'] as String?,
        pricePaise: m['price_paise'] as int,
        stockQty: m['stock_qty'] as int,
        lowStockThreshold: m['low_stock_threshold'] as int,
        trackStock: (m['track_stock'] as int) == 1,
        barcode: m['barcode'] as String?,
        imageBase64: m['image_base64'] as String?,
        dateSystem: (m['date_system'] ?? 'AD') as String,
        mfgDate: m['mfg_date'] as String?,
        expiryDate: m['expiry_date'] as String?,
        remark: m['remark'] as String?,
        rack: m['rack'] as String?,
        col: m['col'] as String?,
        visualHash: m['visual_hash'] as String?,
        keywords: m['keywords'] as String?,
        isGlobal: (m['is_global'] as int? ?? 0) == 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(m['updated_at'] as int),
        deletedAt: m['deleted_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(m['deleted_at'] as int),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'company_id': companyId,
        'company_name': companyName,
        'name': name,
        'unit': unit,
        'measure': measure,
        'measure_qty': measureQty,
        'price_paise': pricePaise,
        'stock_qty': stockQty,
        'low_stock_threshold': lowStockThreshold,
        'track_stock': trackStock ? 1 : 0,
        'barcode': barcode,
        'image_base64': imageBase64,
        'date_system': dateSystem,
        'mfg_date': mfgDate,
        'expiry_date': expiryDate,
        'remark': remark,
        'rack': rack,
        'col': col,
        'visual_hash': visualHash,
        'keywords': keywords,
        'is_global': isGlobal ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
        'deleted_at': deletedAt?.millisecondsSinceEpoch,
      };

  Map<String, dynamic> toSupabaseMap(String ownerId) => {
        'id': id,
        'owner_id': ownerId,
        'company_id': companyId,
        'company_name': companyName,
        'name': name,
        'unit': unit,
        'measure': measure,
        'measure_qty': measureQty,
        'price_paise': pricePaise,
        'stock_qty': stockQty,
        'low_stock_threshold': lowStockThreshold,
        'track_stock': trackStock,
        'barcode': barcode,
        'image_base64': imageBase64,
        'date_system': dateSystem,
        'mfg_date': mfgDate,
        'expiry_date': expiryDate,
        'remark': remark,
        'rack': rack,
        'col': col,
        'visual_hash': visualHash,
        'keywords': keywords,
        'is_global': isGlobal,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'deleted_at': deletedAt?.toIso8601String(),
      };
}