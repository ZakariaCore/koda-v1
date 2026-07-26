import 'enums.dart';

class Profile {
  final int id;
  final String name;
  final ProfileType type;
  final String pin;
  final int isActive;
  final String createdAt;

  Profile({
    required this.id,
    required this.name,
    required this.type,
    required this.pin,
    required this.isActive,
    required this.createdAt,
  });

  factory Profile.fromMap(Map<String, dynamic> map) {
    return Profile(
      id: map['id'] as int,
      name: map['name'] as String,
      type: map['type'] as ProfileType,
      pin: map['pin'] as String,
      isActive: map['is_active'] as int,
      createdAt: map['created_at'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'pin': pin,
      'is_active': isActive,
      'created_at': createdAt,
    };
  }
}
