// Қолданбадағы пайдаланушы профилінің негізгі мәндерін сақтайтын қарапайым Model.
class AppUser {
  // Demo профилі мен AuthModel арасындағы өзгермейтін дерек контейнері.
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.avatarUrl,
  });
  // id ішкі профиль кілті, name экранға көрінеді, email demo login нәтижесін танытады.
  final String id, name, email;
  final String? avatarUrl;
}
