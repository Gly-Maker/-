enum Gender { male, female }

class UserProfile {
  final String name;
  final int age;
  final Gender gender;
  final double? height;
  final List<String> diseases;
  final String? dietPreference;

  const UserProfile({
    this.name = '',
    this.age = 0,
    this.gender = Gender.male,
    this.height,
    this.diseases = const [],
    this.dietPreference,
  });

  bool get hasCompletePhysicalInfo => height != null && height! > 0;

  bool get ageInRange => age >= 1 && age <= 120;

  bool get isElderly => age >= 65;

  UserProfile copyWith({
    String? name,
    int? age,
    Gender? gender,
    double? height,
    List<String>? diseases,
    String? dietPreference,
  }) {
    return UserProfile(
      name: name ?? this.name,
      age: age ?? this.age,
      gender: gender ?? this.gender,
      height: height ?? this.height,
      diseases: diseases ?? this.diseases,
      dietPreference: dietPreference ?? this.dietPreference,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'age': age,
      'gender': gender.name,
      'height': height,
      'diseases': diseases.join(','),
      'dietPreference': dietPreference,
    };
  }

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    return UserProfile(
      name: map['name'] as String? ?? '',
      age: map['age'] as int? ?? 0,
      gender: _parseGender(map['gender'] as String?),
      height: (map['height'] as num?)?.toDouble(),
      diseases: (map['diseases'] as String?)
              ?.split(',')
              .where((s) => s.isNotEmpty)
              .toList() ??
          [],
      dietPreference: map['dietPreference'] as String?,
    );
  }

  static Gender _parseGender(String? value) {
    if (value == 'female') return Gender.female;
    return Gender.male;
  }
}