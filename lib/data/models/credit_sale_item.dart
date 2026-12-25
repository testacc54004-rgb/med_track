class CreditSaleItem {
  final String id;
  final String creditSaleId;
  final String? productId;
  final String productName;
  final int qty;
  final int unitPricePaise;
  final int lineTotalPaise;
  final DateTime createdAt;

  const CreditSaleItem({
    required this.id,
    required this.creditSaleId,
    this.productId,
    required this.productName,
    required this.qty,
    required this.unitPricePaise,
    required this.lineTotalPaise,
    required this.createdAt,
  });

  factory CreditSaleItem.fromMap(Map<String, dynamic> m) => CreditSaleItem(
        id: m['id'] as String,
        creditSaleId: m['credit_sale_id'] as String,
        productId: m['product_id'] as String?,
        productName: m['product_name'] as String,
        qty: m['qty'] as int,
        unitPricePaise: m['unit_price_paise'] as int,
        lineTotalPaise: m['line_total_paise'] as int,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'credit_sale_id': creditSaleId,
        'product_id': productId,
        'product_name': productName,
        'qty': qty,
        'unit_price_paise': unitPricePaise,
        'line_total_paise': lineTotalPaise,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  Map<String, dynamic> toSupabaseMap(String ownerId) => {
        'id': id,
        'owner_id': ownerId,
        'credit_sale_id': creditSaleId,
        'product_id': productId,
        'product_name': productName,
        'qty': qty,
        'unit_price_paise': unitPricePaise,
        'line_total_paise': lineTotalPaise,
        'created_at': createdAt.toIso8601String(),
        'updated_at': createdAt.toIso8601String(),
      };
}