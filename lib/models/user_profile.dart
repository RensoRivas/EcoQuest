/// Metadatos locales de presentación. El rol y el correo pertenecen a la sesión.
class UserProfile {
  const UserProfile({
    required this.userId,
    required this.name,
    this.photoPath,
    required this.updatedAt,
  });
  final String userId;
  final String name;
  final String? photoPath;
  final DateTime updatedAt;
  Map<String, dynamic> toJson() => {
    'userId': userId,
    'name': name,
    'photoPath': photoPath,
    'updatedAt': updatedAt.toIso8601String(),
  };
  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    userId: json['userId'] as String,
    name: json['name'] as String,
    photoPath: json['photoPath'] as String?,
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );
}
