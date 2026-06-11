class FamilyContact {
  final String id;
  final String name;
  final String email;
  final String? boundAt;

  const FamilyContact({
    required this.id,
    required this.name,
    required this.email,
    this.boundAt,
  });

  factory FamilyContact.fromJson(Map<String, dynamic> json) {
    return FamilyContact(
      id: json['id'] as String,
      name: json['name'] as String,
      email: json['email'] as String,
      boundAt: json['bound_at'] as String?,
    );
  }
}