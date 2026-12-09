class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.avatarUrl,
  });
  final String id, name, email;
  final String? avatarUrl;
}
