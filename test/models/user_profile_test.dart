import 'package:flutter_test/flutter_test.dart';
import 'package:elderly_health_manager/models/user_profile.dart';

void main() {
  group('UserProfile', () {
    test('constructor creates profile with all fields', () {
      final profile = UserProfile(
        name: '张三',
        age: 68,
        gender: Gender.male,
        height: 170.0,
        diseases: ['高血压'],
        dietPreference: '清淡',
      );

      expect(profile.name, '张三');
      expect(profile.age, 68);
      expect(profile.gender, Gender.male);
      expect(profile.height, 170.0);
      expect(profile.diseases, ['高血压']);
      expect(profile.dietPreference, '清淡');
    });

    test('copyWith creates modified copy', () {
      final original = UserProfile(name: '张三', age: 68);
      final updated = original.copyWith(age: 69, height: 172.0);

      expect(updated.age, 69);
      expect(updated.height, 172.0);
      expect(updated.name, '张三');
    });

    test('hasCompletePhysicalInfo returns false when height missing', () {
      final profile = UserProfile(name: '张三', age: 68);
      expect(profile.hasCompletePhysicalInfo, false);
    });

    test('hasCompletePhysicalInfo returns true when height present', () {
      final profile = UserProfile(name: '张三', age: 68, height: 170.0);
      expect(profile.hasCompletePhysicalInfo, true);
    });

    test('ageInRange returns true for valid age 1-120', () {
      expect(UserProfile(name: '', age: 0).ageInRange, false);
      expect(UserProfile(name: '', age: 1).ageInRange, true);
      expect(UserProfile(name: '', age: 120).ageInRange, true);
      expect(UserProfile(name: '', age: 121).ageInRange, false);
    });

    test('isElderly returns true for age >= 65', () {
      expect(UserProfile(name: '', age: 64).isElderly, false);
      expect(UserProfile(name: '', age: 65).isElderly, true);
      expect(UserProfile(name: '', age: 80).isElderly, true);
    });

    test('toMap and fromMap round-trip preserves all fields', () {
      final original = UserProfile(
        name: '李四',
        age: 72,
        gender: Gender.female,
        height: 158.0,
        diseases: ['高血压', '糖尿病'],
        dietPreference: '清淡',
      );
      final restored = UserProfile.fromMap(original.toMap());
      expect(restored.name, original.name);
      expect(restored.age, original.age);
      expect(restored.gender, original.gender);
      expect(restored.height, original.height);
      expect(restored.diseases, original.diseases);
      expect(restored.dietPreference, original.dietPreference);
    });

    test('fromMap handles int height from JSON', () {
      final map = {'name': '王五', 'age': 50, 'gender': 'male', 'height': 170, 'diseases': '', 'dietPreference': null};
      final profile = UserProfile.fromMap(map);
      expect(profile.height, 170.0);
    });
  });
}