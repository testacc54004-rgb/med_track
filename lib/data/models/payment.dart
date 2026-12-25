class Payment {
  final String id;
  final String customerId;
  final int amountPaise;
  final DateTime paymentDate;
  final String method;
  final String? note;
  final String? receiptNo;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const Payment({
    required this.id,
    required this.customerId,
    required this.amountPaise,
    required this.paymentDate,
    required this.method,
    this.note,
    this.receiptNo,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  factory Payment.fromMap(Map<String, dynamic> m) => Payment(
        id: m['id'] as String,
        customerId: m['customer_id'] as String,
        amountPaise: m['amount_paise'] as int,
        paymentDate:
            DateTime.fromMillisecondsSinceEpoch(m['payment_date'] as int),
        method: m['method'] as String,
        note: m['note'] as String?,
        receiptNo: m['receipt_no'] as String?,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(m['updated_at'] as int),
        deletedAt: m['deleted_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(m['deleted_at'] as int),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'customer_id': customerId,
        'amount_paise': amountPaise,
        'payment_date': paymentDate.millisecondsSinceEpoch,
        'method': method,
        'note': note,
        'receipt_no': receiptNo,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
        'deleted_at': deletedAt?.millisecondsSinceEpoch,
      };

  Map<String, dynamic> toSupabaseMap(String ownerId) => {
        'id': id,
        'owner_id': ownerId,
        'customer_id': customerId,
        'amount_paise': amountPaise,
        'payment_date': paymentDate.toIso8601String(),
        'method': method,
        'note': note,
        'receipt_no': receiptNo,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'deleted_at': deletedAt?.toIso8601String(),
      };
}