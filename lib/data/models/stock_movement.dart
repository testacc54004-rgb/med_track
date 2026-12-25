class StockMovement {
  final String id;
  final String productId;
  final int delta;
  final String reason;
  final String? refId;
  final String? note;
  final DateTime createdAt;

  const StockMovement({
    required this.id,
    required this.productId,
    required this.delta,
    required this.reason,
    this.refId,
    this.note,
    required this.createdAt,
  });

  factory StockMovement.fromMap(Map<String, dynamic> m) => StockMovement(
        id: m['id'] as String,
        productId: m['product_id'] as String,
        delta: m['delta'] as int,
        reason: m['reason'] as String,
        refId: m['ref_id'] as String?,
        note: m['note'] as String?,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'product_id': productId,
        'delta': delta,
        'reason': reason,
        'ref_id': refId,
        'note': note,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  Map<String, dynamic> toSupabaseMap(String ownerId) => {
        'id': id,
        'owner_id': ownerId,
        'product_id': productId,
        'delta': delta,
        'reason': reason,
        'ref_id': refId,
        'note': note,
        'created_at': createdAt.toIso8601String(),
      };
}