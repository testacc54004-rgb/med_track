class Company {
  final String id;
  final String? ownerId;
  final String name;
  final String category;
  final String? imageBase64;
  final bool isGlobal;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const Company({
    required this.id,
    this.ownerId,
    required this.name,
    this.category = 'General',
    this.imageBase64,
    this.isGlobal = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  factory Company.fromMap(Map<String, dynamic> m) => Company(
        id: m['id'] as String,
        ownerId: m['owner_id'] as String?,
        name: m['name'] as String,
        category: (m['category'] ?? 'General') as String,
        imageBase64: m['image_base64'] as String?,
        isGlobal: (m['is_global'] as int? ?? 0) == 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(m['updated_at'] as int),
        deletedAt: m['deleted_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(m['deleted_at'] as int),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'owner_id': ownerId,
        'name': name,
        'category': category,
        'image_base64': imageBase64,
        'is_global': isGlobal ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
        'deleted_at': deletedAt?.millisecondsSinceEpoch,
      };

  Map<String, dynamic> toSupabaseMap(String ownerId) => {
        'id': id,
        'owner_id': ownerId,
        'name': name,
        'category': category,
        'image_base64': imageBase64,
        'is_global': isGlobal,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'deleted_at': deletedAt?.toIso8601String(),
      };
}