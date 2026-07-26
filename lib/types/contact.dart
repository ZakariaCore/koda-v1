class Contact {
  final int? id;
  final int profileId;
  final String name;
  final String? phone;
  final String type; // Wait, in schema.ts, type is CHECK (type IN ('supplier', 'customer', 'both'))
  final String createdAt;

  Contact({
    this.id,
    required this.profileId,
    required this.name,
    this.phone,
    required this.type,
    required this.createdAt,
  });

  factory Contact.fromMap(Map<String, dynamic> map) {
    return Contact(
      id: map['id'] as int?,
      profileId: map['profile_id'] as int,
      name: map['name'] as String,
      phone: map['phone'] as String?,
      type: map['type'] as String,
      createdAt: map['created_at'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'profile_id': profileId,
      'name': name,
      'phone': phone,
      'type': type,
      'created_at': createdAt,
    };
  }
}
