class CreditSale {
  final String id;
  final String customerId;
  final int totalPaise;
  final DateTime saleDate;
  final String? note;
  final String? invoiceNo;
  final bool isVoid;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const CreditSale({
    required this.id,
    required this.customerId,
    required this.totalPaise,
    required this.saleDate,
    this.note,
    this.invoiceNo,
    required this.isVoid,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  factory CreditSale.fromMap(Map<String, dynamic> m) => CreditSale(
        id: m['id'] as String,
        customerId: m['customer_id'] as String,
        totalPaise: m['total_paise'] as int,
        saleDate: DateTime.fromMillisecondsSinceEpoch(m['sale_date'] as int),
        note: m['note'] as String?,
        invoiceNo: m['invoice_no'] as String?,
        isVoid: (m['is_void'] as int) == 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(m['updated_at'] as int),
        deletedAt: m['deleted_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(m['deleted_at'] as int),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'customer_id': customerId,
        'total_paise': totalPaise,
        'sale_date': saleDate.millisecondsSinceEpoch,
        'note': note,
        'invoice_no': invoiceNo,
        'is_void': isVoid ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
        'deleted_at': deletedAt?.millisecondsSinceEpoch,
      };

  Map<String, dynamic> toSupabaseMap(String ownerId) => {
        'id': id,
        'owner_id': ownerId,
        'customer_id': customerId,
        'total_paise': totalPaise,
        'sale_date': saleDate.toIso8601String(),
        'note': note,
        'invoice_no': invoiceNo,
        'is_void': isVoid,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'deleted_at': deletedAt?.toIso8601String(),
      };
}