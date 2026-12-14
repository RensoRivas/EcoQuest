enum UserRole { admin, citizen }

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.role = UserRole.citizen,
    this.photoPath,
  });

  final String id;
  final String name;
  final String email;
  final UserRole role;
  final String? photoPath;
  bool get isAdmin => role == UserRole.admin;

  /// Solo cambia datos de presentación; conserva identidad, correo y rol.
  AppUser withProfile({required String name, required String? photoPath}) =>
      AppUser(
        id: id,
        name: name,
        email: email,
        role: role,
        photoPath: photoPath,
      );
}
