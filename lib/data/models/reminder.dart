class Reminder {
  final String id;
  final String customerId;
  final String type; // 'auto_followup' | 'custom'
  final DateTime scheduledAt;
  final String message;
  final bool isSent;
  final bool isCancelled;
  final int? localNotificationId;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Reminder({
    required this.id,
    required this.customerId,
    required this.type,
    required this.scheduledAt,
    required this.message,
    required this.isSent,
    required this.isCancelled,
    this.localNotificationId,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isPending => !isSent && !isCancelled;

  factory Reminder.fromMap(Map<String, dynamic> m) => Reminder(
        id: m['id'] as String,
        customerId: m['customer_id'] as String,
        type: m['type'] as String,
        scheduledAt:
            DateTime.fromMillisecondsSinceEpoch(m['scheduled_at'] as int),
        message: m['message'] as String,
        isSent: (m['is_sent'] as int) == 1,
        isCancelled: (m['is_cancelled'] as int) == 1,
        localNotificationId: m['local_notification_id'] as int?,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(m['updated_at'] as int),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'customer_id': customerId,
        'type': type,
        'scheduled_at': scheduledAt.millisecondsSinceEpoch,
        'message': message,
        'is_sent': isSent ? 1 : 0,
        'is_cancelled': isCancelled ? 1 : 0,
        'local_notification_id': localNotificationId,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  Map<String, dynamic> toSupabaseMap(String ownerId) => {
        'id': id,
        'owner_id': ownerId,
        'customer_id': customerId,
        'type': type,
        'scheduled_at': scheduledAt.toIso8601String(),
        'message': message,
        'is_sent': isSent,
        'is_cancelled': isCancelled,
        'local_notification_id': localNotificationId,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };
}