class FamilyContact {
  final String id;
  final String name;
  final String phone;
  final String? boundAt;

  const FamilyContact({
    required this.id,
    required this.name,
    required this.phone,
    this.boundAt,
  });

  factory FamilyContact.fromJson(Map<String, dynamic> json) {
    return FamilyContact(
      id: json['id'] as String,
      name: json['name'] as String,
      phone: json['phone'] as String,
      boundAt: json['bound_at'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'bound_at': boundAt,
    };
  }
}