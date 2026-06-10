# 健康评估与智能反馈系统 实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在现有老年人健康管理应用中新增年龄分层评估引擎、智能反馈系统（趋势分析+菜谱推荐）、穿戴设备数据同步服务

**Architecture:** 新增 AssessmentEngine 作为评估核心（年龄插值阈值判断），FeedbackEngine 负责趋势分析和菜谱匹配，DeviceSyncService 封装 Health Connect/HealthKit。所有可配置数据（阈值锚点表、菜谱库）存入外部 JSON，通过 pubspec.yaml assets 加载。

**Tech Stack:** Flutter/Dart, SharedPreferences, fl_chart, flutter_local_notifications, health (社区插件)

---

## 文件结构

### 新建

| 文件 | 职责 |
|------|------|
| `assets/assessment_thresholds.json` | 年龄分层阈值锚点表 |
| `assets/recipes.json` | 菜谱库（25道） |
| `lib/models/user_profile.dart` | 扩展的用户画像数据模型 |
| `lib/services/assessment_engine.dart` | 年龄插值评估引擎 |
| `lib/services/feedback_engine.dart` | 趋势分析 + 菜谱推荐 |
| `lib/services/device_sync_service.dart` | Health Connect/HealthKit 同步 |
| `lib/widgets/feedback_dialog.dart` | 录入后即时反馈弹窗 |
| `lib/widgets/health_advice_card.dart` | 首页持久健康建议卡片 |

### 修改

| 文件 | 变更 |
|------|------|
| `pubspec.yaml` | 添加 health 依赖、声明 assets |
| `lib/pages/profile_page.dart` | 增加性别/身高/疾病/饮食偏好字段 |
| `lib/services/alert_service.dart` | 替换硬编码阈值为 AssessmentEngine |
| `lib/pages/record_page.dart` | 保存后弹反馈弹窗 |
| `lib/pages/home_page.dart` | 加入健康建议卡片区域 |
| `lib/main.dart` | 初始化 DeviceSyncService |

---

### Task 1: 创建数据文件

**Files:**
- Create: `assets/assessment_thresholds.json`
- Create: `assets/recipes.json`
- Modify: `pubspec.yaml`

- [ ] **Step 1: 创建评估阈值锚点表**

Write `assets/assessment_thresholds.json`:

```json
{
  "bloodPressure": {
    "anchors": [
      {"age": 25, "systolicUpper": 130, "systolicLower": 90, "diastolicUpper": 85, "diastolicLower": 60},
      {"age": 35, "systolicUpper": 132, "systolicLower": 90, "diastolicUpper": 85, "diastolicLower": 60},
      {"age": 45, "systolicUpper": 135, "systolicLower": 90, "diastolicUpper": 88, "diastolicLower": 60},
      {"age": 55, "systolicUpper": 138, "systolicLower": 90, "diastolicUpper": 88, "diastolicLower": 60},
      {"age": 65, "systolicUpper": 142, "systolicLower": 90, "diastolicUpper": 90, "diastolicLower": 60},
      {"age": 75, "systolicUpper": 148, "systolicLower": 92, "diastolicUpper": 90, "diastolicLower": 60},
      {"age": 85, "systolicUpper": 152, "systolicLower": 95, "diastolicUpper": 90, "diastolicLower": 60}
    ],
    "highNormalOffset": 5,
    "lowNormalOffset": 5
  },
  "bmi": {
    "adult": {"minAge": 18, "maxAge": 64, "min": 18.5, "max": 23.9},
    "elder": {"minAge": 65, "maxAge": 79, "min": 20.0, "max": 26.9},
    "senior": {"minAge": 80, "min": 22.0, "max": 27.0}
  },
  "bloodSugar": {
    "normalMin": 3.9,
    "normalMax": 6.1,
    "highThreshold": 7.0,
    "lowThreshold": 3.9,
    "elderlyLowThreshold": 4.4,
    "elderlyAgeThreshold": 70
  }
}
```

- [ ] **Step 2: 创建菜谱库**

Write `assets/recipes.json` with 25 recipes:

```json
{
  "recipes": [
    {"id": "r001", "name": "木耳炒山药", "tags": ["低盐", "高纤维", "降压"], "suitableFor": ["高血压", "高血脂"], "avoidFor": [], "season": "全年"},
    {"id": "r002", "name": "芹菜炒香干", "tags": ["低盐", "降压", "高纤维"], "suitableFor": ["高血压"], "avoidFor": [], "season": "全年"},
    {"id": "r003", "name": "洋葱炒鸡蛋", "tags": ["低盐", "降压"], "suitableFor": ["高血压", "高血脂"], "avoidFor": [], "season": "全年"},
    {"id": "r004", "name": "蒜蓉西兰花", "tags": ["低盐", "高纤维", "抗癌"], "suitableFor": ["高血压", "糖尿病"], "avoidFor": [], "season": "全年"},
    {"id": "r005", "name": "冬瓜排骨汤（去油）", "tags": ["低盐", "利尿", "降压"], "suitableFor": ["高血压"], "avoidFor": ["高血脂"], "season": "夏季"},
    {"id": "r006", "name": "清蒸鲈鱼", "tags": ["低盐", "高蛋白", "低脂"], "suitableFor": ["高血压", "高血脂"], "avoidFor": [], "season": "全年"},
    {"id": "r007", "name": "荞麦面", "tags": ["低GI", "高纤维", "降糖"], "suitableFor": ["糖尿病"], "avoidFor": [], "season": "全年"},
    {"id": "r008", "name": "苦瓜炒牛肉", "tags": ["低GI", "降糖", "高蛋白"], "suitableFor": ["糖尿病"], "avoidFor": [], "season": "夏季"},
    {"id": "r009", "name": "燕麦南瓜粥", "tags": ["低GI", "高纤维", "降糖"], "suitableFor": ["糖尿病", "高血压"], "avoidFor": [], "season": "全年"},
    {"id": "r010", "name": "凉拌魔芋丝", "tags": ["低GI", "低热量", "高纤维"], "suitableFor": ["糖尿病", "高血脂"], "avoidFor": [], "season": "夏季"},
    {"id": "r011", "name": "番茄菌菇汤", "tags": ["低盐", "低脂", "高纤维"], "suitableFor": ["高血压", "糖尿病", "高血脂"], "avoidFor": [], "season": "全年"},
    {"id": "r012", "name": "玉米山药排骨汤", "tags": ["均衡营养", "高钙"], "suitableFor": [], "avoidFor": ["糖尿病-重度"], "season": "冬季"},
    {"id": "r013", "name": "清炒空心菜", "tags": ["低盐", "高纤维", "降压"], "suitableFor": ["高血压"], "avoidFor": [], "season": "夏季"},
    {"id": "r014", "name": "鲫鱼豆腐汤", "tags": ["低盐", "高蛋白", "高钙"], "suitableFor": ["高血压"], "avoidFor": [], "season": "全年"},
    {"id": "r015", "name": "蒸紫薯", "tags": ["高纤维", "抗氧化"], "suitableFor": [], "avoidFor": ["糖尿病-重度"], "season": "全年"},
    {"id": "r016", "name": "蒜苗炒豆干", "tags": ["低盐", "降压"], "suitableFor": ["高血压"], "avoidFor": [], "season": "全年"},
    {"id": "r017", "name": "小米红枣粥", "tags": ["低GI", "补气血", "易消化"], "suitableFor": ["糖尿病"], "avoidFor": [], "season": "全年"},
    {"id": "r018", "name": "凉拌木耳黄瓜", "tags": ["低盐", "低热量", "降压", "降脂"], "suitableFor": ["高血压", "高血脂", "糖尿病"], "avoidFor": [], "season": "夏季"},
    {"id": "r019", "name": "蒸鸡蛋羹", "tags": ["高蛋白", "易消化", "低脂"], "suitableFor": [], "avoidFor": [], "season": "全年"},
    {"id": "r020", "name": "菠菜拌粉丝", "tags": ["高纤维", "补铁"], "suitableFor": ["高血压"], "avoidFor": [], "season": "全年"},
    {"id": "r021", "name": "红烧冬瓜", "tags": ["低盐", "利尿", "低热量"], "suitableFor": ["高血压", "糖尿病"], "avoidFor": [], "season": "全年"},
    {"id": "r022", "name": "糙米饭", "tags": ["低GI", "高纤维", "降糖"], "suitableFor": ["糖尿病"], "avoidFor": [], "season": "全年"},
    {"id": "r023", "name": "清蒸鳕鱼", "tags": ["低盐", "高蛋白", "低脂"], "suitableFor": ["高血压", "高血脂"], "avoidFor": [], "season": "全年"},
    {"id": "r024", "name": "山药枸杞鸡汤", "tags": ["均衡营养", "滋补"], "suitableFor": [], "avoidFor": ["高血脂"], "season": "冬季"},
    {"id": "r025", "name": "蒜蓉油麦菜", "tags": ["低盐", "高纤维", "降压"], "suitableFor": ["高血压"], "avoidFor": [], "season": "全年"}
  ]
}
```

- [ ] **Step 3: 更新 pubspec.yaml 添加 assets 和 health 依赖**

在 `pubspec.yaml` 的 `dependencies` 下添加：

```yaml
  health: ^12.0.0
```

在 `flutter:` 下添加 assets 声明（注意 pubspec.yaml 中原有的 uses-material-design: true 之后添加）：

```yaml
  assets:
    - assets/assessment_thresholds.json
    - assets/recipes.json
```

- [ ] **Step 4: 安装依赖并验证 assets 可访问**

Run: `cd /c/Users/86152/StudioProjects/elderly_health_manager && flutter pub get`
Expected: 无报错，成功解析 health 包

- [ ] **Step 5: Commit**

```bash
git add assets/ pubspec.yaml
git commit -m "feat: add assessment thresholds and recipe data files"
```

---

### Task 2: 创建 UserProfile 模型

**Files:**
- Create: `lib/models/user_profile.dart`
- Create: `test/models/user_profile_test.dart`

- [ ] **Step 1: 写 UserProfile 单元测试**

Write `test/models/user_profile_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:elderly_health_manager/models/user_profile.dart';

void main() {
  group('UserProfile', () {
    test('fromPrefs creates profile with all fields', () {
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
  });
}
```

- [ ] **Step 2: 运行测试验证失败**

Run: `cd /c/Users/86152/StudioProjects/elderly_health_manager && flutter test test/models/user_profile_test.dart`
Expected: FAIL（文件不存在）

- [ ] **Step 3: 实现 UserProfile 模型**

Write `lib/models/user_profile.dart`:

```dart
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
      height: map['height'] as double?,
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
```

- [ ] **Step 4: 运行测试验证通过**

Run: `cd /c/Users/86152/StudioProjects/elderly_health_manager && flutter test test/models/user_profile_test.dart`
Expected: 全部 PASS

- [ ] **Step 5: Commit**

```bash
git add lib/models/user_profile.dart test/models/user_profile_test.dart
git commit -m "feat: add UserProfile model with validation"
```

---

### Task 3: 扩展 ProfilePage 用户画像

**Files:**
- Modify: `lib/pages/profile_page.dart`

> 注意：ProfilePage 已有姓名和年龄字段，此 Task 在现有基础上新增性别、身高、疾病标签、饮食偏好四个输入项。widget 测试不在本次范围。

- [ ] **Step 1: 读取 ProfilePage 当前状态以确认插入点**

已读取完毕：`lib/pages/profile_page.dart`。现有 `_nameController` 和 `_ageController`，SharedPreferences key 前缀为 `profile_name`、`profile_age`、`notification_enabled`。

- [ ] **Step 2: 在 `_ProfilePageState` 中新增控制器和存储 key**

在 `_ProfilePageState` 类中的 `_isLoading` 声明之后，添加以下字段：

```dart
  final TextEditingController _heightController = TextEditingController();
  final TextEditingController _diseasesController = TextEditingController();
  final TextEditingController _dietController = TextEditingController();
  Gender _gender = Gender.male;

  static const _keyGender = 'profile_gender';
  static const _keyHeight = 'profile_height';
  static const _keyDiseases = 'profile_diseases';
  static const _keyDietPref = 'profile_diet';
```

- [ ] **Step 3: 更新 `_loadProfile` 方法**

将 `_loadProfile` 方法替换为：

```dart
  Future<void> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _nameController.text = prefs.getString(_keyName) ?? '';
      _ageController.text = prefs.getString(_keyAge) ?? '';
      _heightController.text = prefs.getString(_keyHeight) ?? '';
      _diseasesController.text = prefs.getString(_keyDiseases) ?? '';
      _dietController.text = prefs.getString(_keyDietPref) ?? '';
      _gender = prefs.getString(_keyGender) == 'female' ? Gender.female : Gender.male;
      _notificationsEnabled = prefs.getBool(_keyNotification) ?? true;
      _isLoading = false;
    });
  }
```

- [ ] **Step 4: 添加新字段的保存方法**

在 `_saveAge` 方法之后添加：

```dart
  Future<void> _saveHeight(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyHeight, value);
  }

  Future<void> _saveDiseases(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyDiseases, value);
  }

  Future<void> _saveDietPref(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyDietPref, value);
  }

  Future<void> _saveGender(Gender value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyGender, value.name);
    setState(() => _gender = value);
  }
```

- [ ] **Step 5: 在 `_buildProfileCard` 中插入新控件**

在 `_buildProfileCard` 方法中，年龄 TextField 的 `const SizedBox(height: 12)` 之后、闭合 `Column` 的 `children` 之前的 `]` 之前添加：

```dart
            const SizedBox(height: 12),
            DropdownButtonFormField<Gender>(
              value: _gender,
              decoration: InputDecoration(
                labelText: '性别',
                prefixIcon: const Icon(Icons.people),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              style: const TextStyle(fontSize: 18),
              items: const [
                DropdownMenuItem(value: Gender.male, child: Text('男', style: TextStyle(fontSize: 18))),
                DropdownMenuItem(value: Gender.female, child: Text('女', style: TextStyle(fontSize: 18))),
              ],
              onChanged: (v) { if (v != null) _saveGender(v); },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _heightController,
              decoration: InputDecoration(
                labelText: '身高 (cm)',
                hintText: '请输入身高，用于BMI计算',
                prefixIcon: const Icon(Icons.height),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              style: const TextStyle(fontSize: 18),
              keyboardType: TextInputType.number,
              onChanged: _saveHeight,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _diseasesController,
              decoration: InputDecoration(
                labelText: '疾病标签',
                hintText: '用逗号分隔，如：高血压,糖尿病',
                prefixIcon: const Icon(Icons.medical_services),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              style: const TextStyle(fontSize: 18),
              onChanged: _saveDiseases,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _dietController,
              decoration: InputDecoration(
                labelText: '饮食偏好',
                hintText: '如：清淡、无辣、喜酸',
                prefixIcon: const Icon(Icons.restaurant),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              style: const TextStyle(fontSize: 18),
              onChanged: _saveDietPref,
            ),
```

- [ ] **Step 6: 更新 `dispose` 方法**

替换 `dispose` 方法：

```dart
  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _heightController.dispose();
    _diseasesController.dispose();
    _dietController.dispose();
    super.dispose();
  }
```

- [ ] **Step 7: 在文件头部添加 UserProfile import**

```dart
import '../models/user_profile.dart';
```

- [ ] **Step 8: 编译验证**

Run: `cd /c/Users/86152/StudioProjects/elderly_health_manager && flutter analyze lib/pages/profile_page.dart`
Expected: No issues found

- [ ] **Step 9: Commit**

```bash
git add lib/pages/profile_page.dart
git commit -m "feat: extend profile with gender, height, diseases and diet preference"
```

---

### Task 4: 创建 AssessmentEngine 评估引擎

**Files:**
- Create: `lib/services/assessment_engine.dart`
- Create: `test/services/assessment_engine_test.dart`

- [ ] **Step 1: 写 AssessmentEngine 测试**

Write `test/services/assessment_engine_test.dart`:

```dart
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:elderly_health_manager/models/health_record.dart';
import 'package:elderly_health_manager/services/assessment_engine.dart';

const _testThresholdsJson = '''
{
  "bloodPressure": {
    "anchors": [
      {"age": 25, "systolicUpper": 130, "systolicLower": 90, "diastolicUpper": 85, "diastolicLower": 60},
      {"age": 65, "systolicUpper": 142, "systolicLower": 90, "diastolicUpper": 90, "diastolicLower": 60},
      {"age": 85, "systolicUpper": 152, "systolicLower": 95, "diastolicUpper": 90, "diastolicLower": 60}
    ],
    "highNormalOffset": 5,
    "lowNormalOffset": 5
  },
  "bmi": {
    "adult": {"minAge": 18, "maxAge": 64, "min": 18.5, "max": 23.9},
    "elder": {"minAge": 65, "maxAge": 79, "min": 20.0, "max": 26.9},
    "senior": {"minAge": 80, "min": 22.0, "max": 27.0}
  },
  "bloodSugar": {
    "normalMin": 3.9,
    "normalMax": 6.1,
    "highThreshold": 7.0,
    "lowThreshold": 3.9,
    "elderlyLowThreshold": 4.4,
    "elderlyAgeThreshold": 70
  }
}
''';

AssessmentEngine createEngine() {
  return AssessmentEngine(jsonDecode(_testThresholdsJson) as Map<String, dynamic>);
}

void main() {
  group('AssessmentEngine - BloodPressure', () {
    test('normal BP at age 30 (linear interpolation)', () {
      final engine = createEngine();
      final result = engine.assessBp(30, 120, 80);
      expect(result.level, AssessmentLevel.normal);
    });

    test('high BP at age 70 (above elderly threshold)', () {
      final engine = createEngine();
      final result = engine.assessBp(70, 150, 95);
      expect(result.level, AssessmentLevel.high);
    });

    test('low BP below universal lower bounds', () {
      final engine = createEngine();
      final result = engine.assessBp(40, 85, 55);
      expect(result.level, AssessmentLevel.low);
    });

    test('high normal BP (close to upper bound)', () {
      final engine = createEngine();
      // age 25: systolicUpper=130, highNormalOffset=5 → highNormal starts at 125
      final result = engine.assessBp(25, 127, 80);
      expect(result.level, AssessmentLevel.highNormal);
    });

    test('linear interpolation between anchors', () {
      final engine = createEngine();
      // age 45: between 25(130) and 65(142) → 130 + (142-130)*(45-25)/(65-25) = 130 + 12*20/40 = 136
      final result = engine.assessBp(45, 133, 82);
      expect(result.level, AssessmentLevel.normal);
    });

    test('age below youngest anchor uses nearest', () {
      final engine = createEngine();
      final result = engine.assessBp(20, 125, 80);
      expect(result.level, AssessmentLevel.normal);
    });

    test('age above oldest anchor uses nearest', () {
      final engine = createEngine();
      // age 90: uses 85 anchor → systolicUpper=152
      final result = engine.assessBp(90, 155, 88);
      expect(result.level, AssessmentLevel.high);
    });
  });

  group('AssessmentEngine - BloodSugar', () {
    test('normal BS at any age', () {
      final engine = createEngine();
      final result = engine.assessBs(50, 5.2);
      expect(result.level, AssessmentLevel.normal);
    });

    test('high BS', () {
      final engine = createEngine();
      final result = engine.assessBs(50, 7.5);
      expect(result.level, AssessmentLevel.high);
    });

    test('low BS for young person (3.7 below 3.9)', () {
      final engine = createEngine();
      final result = engine.assessBs(40, 3.7);
      expect(result.level, AssessmentLevel.low);
    });

    test('low BS elderly threshold (4.2 below 4.4 for age 75)', () {
      final engine = createEngine();
      final result = engine.assessBs(75, 4.2);
      expect(result.level, AssessmentLevel.low);
    });

    test('4.2 is normal for young person (above 3.9)', () {
      final engine = createEngine();
      final result = engine.assessBs(40, 4.2);
      expect(result.level, AssessmentLevel.normal);
    });

    test('BS high normal (between normalMax and highThreshold)', () {
      final engine = createEngine();
      final result = engine.assessBs(40, 6.5);
      expect(result.level, AssessmentLevel.highNormal);
    });
  });

  group('AssessmentEngine - BMI', () {
    test('BMI for adult', () {
      final engine = createEngine();
      final result = engine.assessWeight(40, 70, 175);
      // BMI = 70/(1.75²) = 22.9, adult range 18.5-23.9 → normal
      expect(result.level, AssessmentLevel.normal);
    });

    test('BMI for elder (65-79)', () {
      final engine = createEngine();
      final result = engine.assessWeight(70, 70, 170);
      // BMI = 70/(1.7²) = 24.2, elder range 20-26.9 → normal
      expect(result.level, AssessmentLevel.normal);
    });

    test('BMI low for elder', () {
      final engine = createEngine();
      final result = engine.assessWeight(70, 50, 170);
      // BMI = 50/(1.7²) = 17.3, elder min 20 → low
      expect(result.level, AssessmentLevel.low);
    });

    test('BMI for senior (80+)', () {
      final engine = createEngine();
      final result = engine.assessWeight(82, 65, 165);
      // BMI = 65/(1.65²) = 23.9, senior range 22-27 → normal
      expect(result.level, AssessmentLevel.normal);
    });

    test('height zero returns normal (degraded)', () {
      final engine = createEngine();
      final result = engine.assessWeight(50, 70, 0);
      expect(result.level, AssessmentLevel.normal);
    });
  });

  group('AssessmentEngine - assessRecord', () {
    test('routes to BP assessment', () {
      final engine = createEngine();
      final record = HealthRecord(type: 'bp', value1: 150, value2: 95, unit: 'mmHg', recordTime: DateTime.now());
      final result = engine.assessRecord(record, 70);
      expect(result.level, AssessmentLevel.high);
    });

    test('routes to BS assessment', () {
      final engine = createEngine();
      final record = HealthRecord(type: 'bs', value1: 5.0, value2: null, unit: 'mmol/L', recordTime: DateTime.now());
      final result = engine.assessRecord(record, 50);
      expect(result.level, AssessmentLevel.normal);
    });

    test('routes to weight assessment', () {
      final engine = createEngine();
      final record = HealthRecord(type: 'weight', value1: 70, value2: null, unit: 'kg', recordTime: DateTime.now());
      final result = engine.assessRecord(record, 40, height: 175);
      expect(result.level, AssessmentLevel.normal);
    });

    test('unknown type returns normal', () {
      final engine = createEngine();
      final record = HealthRecord(type: 'unknown', value1: 100, value2: null, unit: '', recordTime: DateTime.now());
      final result = engine.assessRecord(record, 40);
      expect(result.level, AssessmentLevel.normal);
    });
  });
}
```

- [ ] **Step 2: 运行测试验证失败**

Run: `cd /c/Users/86152/StudioProjects/elderly_health_manager && flutter test test/services/assessment_engine_test.dart`
Expected: FAIL（文件不存在）

- [ ] **Step 3: 实现 AssessmentEngine**

Write `lib/services/assessment_engine.dart`:

```dart
import '../models/health_record.dart';

enum AssessmentLevel { normal, highNormal, high, low }

class AssessmentResult {
  final AssessmentLevel level;
  final String type;
  final String message;
  final double? bmi;

  const AssessmentResult({
    required this.level,
    required this.type,
    required this.message,
    this.bmi,
  });

  bool get isAbnormal => level == AssessmentLevel.high || level == AssessmentLevel.low;
}

class AssessmentEngine {
  final Map<String, dynamic> _thresholds;

  AssessmentEngine(this._thresholds);

  AssessmentResult assessRecord(HealthRecord record, int age, {double? height}) {
    switch (record.type) {
      case 'bp':
        return assessBp(age, record.value1, record.value2 ?? 0);
      case 'bs':
        return assessBs(age, record.value1);
      case 'weight':
        return assessWeight(age, record.value1, height ?? 0);
      default:
        return const AssessmentResult(level: AssessmentLevel.normal, type: '', message: '');
    }
  }

  AssessmentResult assessBp(int age, double systolic, double diastolic) {
    final t = _interpolateBp(age);
    final systolicLevel = _classifyWithOffset(systolic, t.systolicLower, t.systolicUpper, t.highNormalOffset, t.lowNormalOffset);
    final diastolicLevel = _classifyWithOffset(diastolic, t.diastolicLower, t.diastolicUpper, t.highNormalOffset, t.lowNormalOffset);
    final level = _worseLevel(systolicLevel, diastolicLevel);

    final sb = [
      if (level == AssessmentLevel.normal) '血压正常',
      if (level == AssessmentLevel.highNormal) '血压处于正常高值，建议关注',
      if (level == AssessmentLevel.high) '血压偏高',
      if (level == AssessmentLevel.low) '血压偏低',
    ].first;

    return AssessmentResult(level: level, type: 'bp', message: '$sb（收缩压 ${systolic.toInt()} / 舒张压 ${diastolic.toInt()} mmHg）');
  }

  AssessmentResult assessBs(int age, double glucose) {
    final bs = _thresholds['bloodSugar'] as Map<String, dynamic>;
    final highThreshold = (bs['highThreshold'] as num).toDouble();
    final lowThreshold = (bs['lowThreshold'] as num).toDouble();
    final normalMin = (bs['normalMin'] as num).toDouble();
    final normalMax = (bs['normalMax'] as num).toDouble();
    final elderlyLow = (bs['elderlyLowThreshold'] as num).toDouble();
    final elderlyAge = bs['elderlyAgeThreshold'] as int;

    final actualLowThreshold = age >= elderlyAge ? elderlyLow : lowThreshold;

    if (glucose >= highThreshold) {
      return AssessmentResult(level: AssessmentLevel.high, type: 'bs', message: '血糖偏高（$glucose mmol/L），请注意饮食控制');
    }
    if (glucose <= actualLowThreshold) {
      return AssessmentResult(level: AssessmentLevel.low, type: 'bs', message: '血糖偏低（$glucose mmol/L），建议及时补充糖分');
    }
    if (glucose > normalMax) {
      return AssessmentResult(level: AssessmentLevel.highNormal, type: 'bs', message: '血糖处于正常高值（$glucose mmol/L）');
    }
    return AssessmentResult(level: AssessmentLevel.normal, type: 'bs', message: '血糖正常（$glucose mmol/L）');
  }

  AssessmentResult assessWeight(int age, double weight, double height) {
    if (height <= 0) {
      return const AssessmentResult(level: AssessmentLevel.normal, type: 'weight', message: '请完善身高信息以评估体重');
    }

    final heightM = height / 100;
    final bmi = weight / (heightM * heightM);

    final bmiConfig = _thresholds['bmi'] as Map<String, dynamic>;
    double minBmi;
    double maxBmi;

    final senior = bmiConfig['senior'] as Map<String, dynamic>;
    final seniorMinAge = senior['minAge'] as int;
    if (age >= seniorMinAge) {
      minBmi = (senior['min'] as num).toDouble();
      maxBmi = (senior['max'] as num).toDouble();
    } else {
      final elder = bmiConfig['elder'] as Map<String, dynamic>;
      final elderMinAge = elder['minAge'] as int;
      if (age >= elderMinAge) {
        minBmi = (elder['min'] as num).toDouble();
        maxBmi = (elder['max'] as num).toDouble();
      } else {
        final adult = bmiConfig['adult'] as Map<String, dynamic>;
        minBmi = (adult['min'] as num).toDouble();
        maxBmi = (adult['max'] as num).toDouble();
      }
    }

    final level = _classifyValue(bmi, minBmi, maxBmi);
    final status = {
      AssessmentLevel.normal: '体重适宜',
      AssessmentLevel.high: '体重偏高',
      AssessmentLevel.low: '体重偏低',
    }[level]!;

    return AssessmentResult(
      level: level,
      type: 'weight',
      message: '$status（BMI ${bmi.toStringAsFixed(1)}）',
      bmi: bmi,
    );
  }

  _BpThresholds _interpolateBp(int age) {
    final bp = _thresholds['bloodPressure'] as Map<String, dynamic>;
    final anchors = (bp['anchors'] as List<dynamic>).cast<Map<String, dynamic>>();
    final highNormalOffset = (bp['highNormalOffset'] as num).toDouble();
    final lowNormalOffset = (bp['lowNormalOffset'] as num).toDouble();

    if (age <= anchors.first['age']) {
      final a = anchors.first;
      return _BpThresholds(
        systolicUpper: (a['systolicUpper'] as num).toDouble(),
        systolicLower: (a['systolicLower'] as num).toDouble(),
        diastolicUpper: (a['diastolicUpper'] as num).toDouble(),
        diastolicLower: (a['diastolicLower'] as num).toDouble(),
        highNormalOffset: highNormalOffset,
        lowNormalOffset: lowNormalOffset,
      );
    }

    if (age >= anchors.last['age']) {
      final a = anchors.last;
      return _BpThresholds(
        systolicUpper: (a['systolicUpper'] as num).toDouble(),
        systolicLower: (a['systolicLower'] as num).toDouble(),
        diastolicUpper: (a['diastolicUpper'] as num).toDouble(),
        diastolicLower: (a['diastolicLower'] as num).toDouble(),
        highNormalOffset: highNormalOffset,
        lowNormalOffset: lowNormalOffset,
      );
    }

    for (int i = 0; i < anchors.length - 1; i++) {
      final a1 = anchors[i];
      final a2 = anchors[i + 1];
      final age1 = a1['age'] as int;
      final age2 = a2['age'] as int;
      if (age >= age1 && age <= age2) {
        final t = (age - age1) / (age2 - age1);
        return _BpThresholds(
          systolicUpper: _lerp((a1['systolicUpper'] as num).toDouble(), (a2['systolicUpper'] as num).toDouble(), t),
          systolicLower: _lerp((a1['systolicLower'] as num).toDouble(), (a2['systolicLower'] as num).toDouble(), t),
          diastolicUpper: _lerp((a1['diastolicUpper'] as num).toDouble(), (a2['diastolicUpper'] as num).toDouble(), t),
          diastolicLower: _lerp((a1['diastolicLower'] as num).toDouble(), (a2['diastolicLower'] as num).toDouble(), t),
          highNormalOffset: highNormalOffset,
          lowNormalOffset: lowNormalOffset,
        );
      }
    }

    final a = anchors.last;
    return _BpThresholds(
      systolicUpper: (a['systolicUpper'] as num).toDouble(),
      systolicLower: (a['systolicLower'] as num).toDouble(),
      diastolicUpper: (a['diastolicUpper'] as num).toDouble(),
      diastolicLower: (a['diastolicLower'] as num).toDouble(),
      highNormalOffset: highNormalOffset,
      lowNormalOffset: lowNormalOffset,
    );
  }

  double _lerp(double a, double b, double t) => a + (b - a) * t;

  AssessmentLevel _classifyValue(double value, double lower, double upper) {
    if (value > upper) return AssessmentLevel.high;
    if (value < lower) return AssessmentLevel.low;
    return AssessmentLevel.normal;
  }

  AssessmentLevel _classifyWithOffset(double value, double lower, double upper, double highOffset, double lowOffset) {
    if (value > upper) return AssessmentLevel.high;
    if (value < lower) return AssessmentLevel.low;
    if (value >= upper - highOffset) return AssessmentLevel.highNormal;
    if (value <= lower + lowOffset) return AssessmentLevel.highNormal;
    return AssessmentLevel.normal;
  }

  AssessmentLevel _worseLevel(AssessmentLevel a, AssessmentLevel b) {
    const order = {
      AssessmentLevel.normal: 0,
      AssessmentLevel.highNormal: 1,
      AssessmentLevel.high: 2,
      AssessmentLevel.low: 2,
    };
    return (order[a]! >= order[b]!) ? a : b;
  }
}

class _BpThresholds {
  final double systolicUpper;
  final double systolicLower;
  final double diastolicUpper;
  final double diastolicLower;
  final double highNormalOffset;
  final double lowNormalOffset;

  const _BpThresholds({
    required this.systolicUpper,
    required this.systolicLower,
    required this.diastolicUpper,
    required this.diastolicLower,
    required this.highNormalOffset,
    required this.lowNormalOffset,
  });
}
```

- [ ] **Step 4: 运行测试验证通过**

Run: `cd /c/Users/86152/StudioProjects/elderly_health_manager && flutter test test/services/assessment_engine_test.dart`
Expected: 全部 PASS（22 tests）

- [ ] **Step 5: Commit**

```bash
git add lib/services/assessment_engine.dart test/services/assessment_engine_test.dart
git commit -m "feat: add AssessmentEngine with age-based interpolation"
```

---

### Task 5: 重构 AlertService 调用 AssessmentEngine

**Files:**
- Modify: `lib/services/alert_service.dart`

> AlertService 目前使用硬编码阈值（bpSystolicHigh=140 等），改为调用 AssessmentEngine 评估。

- [ ] **Step 1: 添加 import 和字段**

在 `alert_service.dart` 顶部添加 import：

```dart
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'assessment_engine.dart';
```

在 `AlertService` 类中添加：

```dart
  AssessmentEngine? _engine;

  Future<AssessmentEngine> _getEngine() async {
    if (_engine != null) return _engine!;
    final jsonStr = await rootBundle.loadString('assets/assessment_thresholds.json');
    _engine = AssessmentEngine(jsonDecode(jsonStr) as Map<String, dynamic>);
    return _engine!;
  }
```

- [ ] **Step 2: 替换硬编码阈值常量**

删除 AlertService 中的常量声明：

```dart
  // 删除以下行：
  // static const double bpSystolicHigh = 140;
  // static const double bpDiastolicHigh = 90;
  // static const double bpSystolicLow = 90;
  // static const double bpDiastolicLow = 60;
  // static const double bsHigh = 7.0;
  // static const double bsLow = 3.9;
```

- [ ] **Step 3: 重构 `_checkBp` 方法使用 AssessmentEngine**

替换 `_checkBp` 方法：

```dart
  Future<void> _checkBp(List<HealthRecord> records) async {
    final prefs = await SharedPreferences.getInstance();
    final age = int.tryParse(prefs.getString('profile_age') ?? '') ?? 0;
    final engine = await _getEngine();

    int consecutiveHigh = 0;
    int consecutiveLow = 0;

    for (final r in records) {
      final result = engine.assessBp(age, r.value1, r.value2 ?? 0);

      if (result.level == AssessmentLevel.high) {
        consecutiveHigh++;
        consecutiveLow = 0;
      } else if (result.level == AssessmentLevel.low) {
        consecutiveLow++;
        consecutiveHigh = 0;
      } else {
        consecutiveHigh = 0;
        consecutiveLow = 0;
        break;
      }

      if (consecutiveHigh >= consecutiveThreshold) {
        _showNotification(
          id: 1,
          title: '血压偏高提醒',
          body: '最近$consecutiveHigh次血压均偏高，建议休息片刻后复测，如持续偏高请就医咨询。',
        );
        break;
      }
      if (consecutiveLow >= consecutiveThreshold) {
        _showNotification(
          id: 2,
          title: '血压偏低提醒',
          body: '最近$consecutiveLow次血压均偏低，请注意休息，如有头晕等症状请及时就医。',
        );
        break;
      }
    }
  }
```

- [ ] **Step 4: 重构 `_checkBs` 方法使用 AssessmentEngine**

替换 `_checkBs` 方法：

```dart
  Future<void> _checkBs(List<HealthRecord> records) async {
    final prefs = await SharedPreferences.getInstance();
    final age = int.tryParse(prefs.getString('profile_age') ?? '') ?? 0;
    final engine = await _getEngine();

    int consecutiveHigh = 0;
    int consecutiveLow = 0;

    for (final r in records) {
      final result = engine.assessBs(age, r.value1);

      if (result.level == AssessmentLevel.high) {
        consecutiveHigh++;
        consecutiveLow = 0;
      } else if (result.level == AssessmentLevel.low) {
        consecutiveLow++;
        consecutiveHigh = 0;
      } else {
        consecutiveHigh = 0;
        consecutiveLow = 0;
        break;
      }

      if (consecutiveHigh >= consecutiveThreshold) {
        _showNotification(
          id: 3,
          title: '血糖偏高提醒',
          body: '最近$consecutiveHigh次血糖均偏高，建议控制饮食并复测，如持续偏高请就医。',
        );
        break;
      }
      if (consecutiveLow >= consecutiveThreshold) {
        _showNotification(
          id: 4,
          title: '血糖偏低提醒',
          body: '最近$consecutiveLow次血糖均偏低，请注意补充糖分，如有不适请及时就医。',
        );
        break;
      }
    }
  }
```

- [ ] **Step 5: 编译验证**

Run: `cd /c/Users/86152/StudioProjects/elderly_health_manager && flutter analyze lib/services/alert_service.dart`
Expected: No issues found

- [ ] **Step 6: Commit**

```bash
git add lib/services/alert_service.dart
git commit -m "refactor: use AssessmentEngine instead of hardcoded thresholds in AlertService"
```

---

### Task 6: 创建 FeedbackEngine 反馈引擎

**Files:**
- Create: `lib/services/feedback_engine.dart`
- Create: `test/services/feedback_engine_test.dart`

- [ ] **Step 1: 写 FeedbackEngine 测试**

Write `test/services/feedback_engine_test.dart`:

```dart
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:elderly_health_manager/models/health_record.dart';
import 'package:elderly_health_manager/services/assessment_engine.dart';
import 'package:elderly_health_manager/services/feedback_engine.dart';

const _testRecipesJson = '''
{
  "recipes": [
    {"id": "r001", "name": "木耳炒山药", "tags": ["低盐", "高纤维", "降压"], "suitableFor": ["高血压"], "avoidFor": [], "season": "全年"},
    {"id": "r002", "name": "荞麦面", "tags": ["低GI", "高纤维", "降糖"], "suitableFor": ["糖尿病"], "avoidFor": [], "season": "全年"},
    {"id": "r003", "name": "清蒸鲈鱼", "tags": ["低盐", "高蛋白", "低脂"], "suitableFor": ["高血压", "高血脂"], "avoidFor": [], "season": "全年"},
    {"id": "r004", "name": "番茄菌菇汤", "tags": ["低盐", "低脂", "高纤维"], "suitableFor": ["高血压", "糖尿病"], "avoidFor": [], "season": "全年"},
    {"id": "r005", "name": "苦瓜炒牛肉", "tags": ["低GI", "降糖", "高蛋白"], "suitableFor": ["糖尿病"], "avoidFor": [], "season": "夏季"}
  ]
}
''';

void main() {
  group('FeedbackEngine - Trend Analysis', () {
    test('stable trend when values are close', () {
      final engine = FeedbackEngine();
      final records = [
        _bp(130, 80, 1),
        _bp(132, 82, 2),
        _bp(131, 81, 3),
        _bp(133, 80, 4),
        _bp(130, 82, 5),
      ];
      final trend = engine.analyzeTrend(records, 7);
      expect(trend, TrendType.stable);
    });

    test('rising trend when recent values higher', () {
      final engine = FeedbackEngine();
      final records = [
        _bp(120, 75, 6),
        _bp(122, 76, 5),
        _bp(125, 78, 4),
        _bp(135, 82, 3),
        _bp(138, 85, 2),
        _bp(142, 88, 1),
      ];
      final trend = engine.analyzeTrend(records, 7);
      expect(trend, TrendType.rising);
    });

    test('falling trend when recent values lower', () {
      final engine = FeedbackEngine();
      final records = [
        _bp(145, 90, 6),
        _bp(140, 88, 5),
        _bp(135, 85, 4),
        _bp(128, 80, 3),
        _bp(125, 78, 2),
        _bp(122, 75, 1),
      ];
      final trend = engine.analyzeTrend(records, 7);
      expect(trend, TrendType.falling);
    });

    test('empty records returns noData', () {
      final engine = FeedbackEngine();
      final trend = engine.analyzeTrend([], 7);
      expect(trend, TrendType.noData);
    });

    test('single record returns noData', () {
      final engine = FeedbackEngine();
      final trend = engine.analyzeTrend([_bp(130, 80, 0)], 7);
      expect(trend, TrendType.noData);
    });
  });

  group('FeedbackEngine - Recipe Matching', () {
    test('high BP recommends low-salt recipes', () {
      final engine = FeedbackEngine();
      final recipes = (jsonDecode(_testRecipesJson)['recipes'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final matched = engine.matchRecipes(
        recipes,
        diseases: ['高血压'],
        bpAbnormal: true,
        bsAbnormal: false,
      );
      expect(matched, isNotEmpty);
      expect(matched.any((r) => r['id'] == 'r001'), true);
      expect(matched.any((r) => r['id'] == 'r003'), true);
    });

    test('high BS recommends low-GI recipes', () {
      final engine = FeedbackEngine();
      final recipes = (jsonDecode(_testRecipesJson)['recipes'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final matched = engine.matchRecipes(
        recipes,
        diseases: ['糖尿病'],
        bpAbnormal: false,
        bsAbnormal: true,
      );
      expect(matched.any((r) => r['id'] == 'r002'), true);
    });

    test('both high BP and BS finds intersection', () {
      final engine = FeedbackEngine();
      final recipes = (jsonDecode(_testRecipesJson)['recipes'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final matched = engine.matchRecipes(
        recipes,
        diseases: ['高血压', '糖尿病'],
        bpAbnormal: true,
        bsAbnormal: true,
      );
      expect(matched.any((r) => r['id'] == 'r004'), true);
    });

    test('all normal recommends balanced recipes', () {
      final engine = FeedbackEngine();
      final recipes = (jsonDecode(_testRecipesJson)['recipes'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final matched = engine.matchRecipes(
        recipes,
        diseases: [],
        bpAbnormal: false,
        bsAbnormal: false,
      );
      expect(matched.length, greaterThanOrEqualTo(1));
    });
  });

  group('FeedbackEngine - Dedup', () {
    test('excludes recently recommended recipes', () {
      final engine = FeedbackEngine();
      engine.addToRecentRecommendations(['r001', 'r003']);
      final recipes = (jsonDecode(_testRecipesJson)['recipes'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final matched = engine.matchRecipes(
        recipes,
        diseases: ['高血压'],
        bpAbnormal: true,
        bsAbnormal: false,
      );
      expect(matched.any((r) => r['id'] == 'r001'), false);
      expect(matched.any((r) => r['id'] == 'r003'), false);
    });

    test('clears expired recommendations', () {
      final engine = FeedbackEngine();
      engine.addToRecentRecommendations(['r001'], timestamp: DateTime.now().subtract(const Duration(hours: 25)));
      final recipes = (jsonDecode(_testRecipesJson)['recipes'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final matched = engine.matchRecipes(
        recipes,
        diseases: ['高血压'],
        bpAbnormal: true,
        bsAbnormal: false,
      );
      expect(matched.any((r) => r['id'] == 'r001'), true);
    });
  });
}

HealthRecord _bp(double systolic, double diastolic, int daysAgo) {
  return HealthRecord(
    id: daysAgo,
    type: 'bp',
    value1: systolic,
    value2: diastolic,
    unit: 'mmHg',
    recordTime: DateTime.now().subtract(Duration(days: daysAgo)),
  );
}
```

- [ ] **Step 2: 运行测试验证失败**

Run: `cd /c/Users/86152/StudioProjects/elderly_health_manager && flutter test test/services/feedback_engine_test.dart`
Expected: FAIL（文件不存在）

- [ ] **Step 3: 实现 FeedbackEngine**

Write `lib/services/feedback_engine.dart`:

```dart
import '../models/health_record.dart';

enum TrendType { rising, falling, stable, volatile, noData }

class FeedbackEngine {
  final List<_RecentRecipe> _recentRecipes = [];

  TrendType analyzeTrend(List<HealthRecord> records, int dayRange) {
    if (records.length < 2) return TrendType.noData;

    final sorted = List<HealthRecord>.from(records)
      ..sort((a, b) => a.recordTime.compareTo(b.recordTime));

    final values = sorted.map((r) => r.value1).toList();
    if (values.length < 3) return TrendType.noData;

    final range = values.reduce((a, b) => a > b ? a : b) -
        values.reduce((a, b) => a < b ? a : b);

    if (range == 0) return TrendType.stable;

    final mid = values.length ~/ 2;
    final firstHalf = values.sublist(0, mid);
    final secondHalf = values.sublist(mid);

    final firstAvg = firstHalf.reduce((a, b) => a + b) / firstHalf.length;
    final secondAvg = secondHalf.reduce((a, b) => a + b) / secondHalf.length;

    final changePercent = ((secondAvg - firstAvg) / firstAvg * 100).abs();

    if (changePercent > 20) return TrendType.volatile;
    if (secondAvg > firstAvg * 1.05) return TrendType.rising;
    if (firstAvg > secondAvg * 1.05) return TrendType.falling;
    return TrendType.stable;
  }

  List<Map<String, dynamic>> matchRecipes(
    List<Map<String, dynamic>> allRecipes, {
    required List<String> diseases,
    required bool bpAbnormal,
    required bool bsAbnormal,
    int count = 3,
  }) {
    _cleanExpiredRecommendations();

    var candidates = List<Map<String, dynamic>>.from(allRecipes);

    // Filter: exclude recently recommended
    final recentIds = _recentRecipes.map((r) => r.recipeId).toSet();
    candidates = candidates.where((r) => !recentIds.contains(r['id'])).toList();

    // If all filtered out, reset
    if (candidates.isEmpty) {
      candidates = List<Map<String, dynamic>>.from(allRecipes);
      _recentRecipes.clear();
    }

    // Score each recipe
    final scored = candidates.map((r) {
      int score = 0;
      final tags = (r['tags'] as List<dynamic>).cast<String>();
      final suitableFor = (r['suitableFor'] as List<dynamic>).cast<String>();
      final avoidFor = (r['avoidFor'] as List<dynamic>).cast<String>();

      for (final disease in diseases) {
        if (suitableFor.contains(disease)) score += 3;
        if (avoidFor.contains(disease)) score -= 10;
      }

      if (bpAbnormal) {
        if (tags.contains('低盐') || tags.contains('降压')) score += 3;
      }
      if (bsAbnormal) {
        if (tags.contains('低GI') || tags.contains('降糖')) score += 3;
        if (tags.contains('高淀粉')) score -= 5;
      }
      if (!bpAbnormal && !bsAbnormal) {
        if (tags.contains('均衡营养')) score += 2;
      }

      return MapEntry(r, score);
    }).toList();

    scored.sort((a, b) => b.value.compareTo(a.value));

    final result = scored.take(count).map((e) => e.key).toList();
    _recentRecipes.addAll(result.map((r) => _RecentRecipe(r['id'] as String)));
    return result;
  }

  void addToRecentRecommendations(List<String> ids, {DateTime? timestamp}) {
    _recentRecipes.addAll(ids.map((id) => _RecentRecipe(id, time: timestamp ?? DateTime.now())));
  }

  void _cleanExpiredRecommendations() {
    final cutoff = DateTime.now().subtract(const Duration(hours: 24));
    _recentRecipes.removeWhere((r) => r.time.isBefore(cutoff));
  }

  String describeTrend(TrendType trend, String typeName) {
    switch (trend) {
      case TrendType.stable:
        return '$typeName近期趋势稳定';
      case TrendType.rising:
        return '$typeName近期有上升趋势，建议关注';
      case TrendType.falling:
        return '$typeName近期有下降趋势';
      case TrendType.volatile:
        return '$typeName近期波动较大，建议规律测量';
      case TrendType.noData:
        return '$typeName数据不足，继续记录以查看趋势';
    }
  }
}

class _RecentRecipe {
  final String recipeId;
  final DateTime time;
  const _RecentRecipe(this.recipeId, {DateTime? time}) : time = time ?? DateTime.now();
}
```

- [ ] **Step 4: 运行测试验证通过**

Run: `cd /c/Users/86152/StudioProjects/elderly_health_manager && flutter test test/services/feedback_engine_test.dart`
Expected: 全部 PASS（11 tests）

- [ ] **Step 5: Commit**

```bash
git add lib/services/feedback_engine.dart test/services/feedback_engine_test.dart
git commit -m "feat: add FeedbackEngine with trend analysis and recipe matching"
```

---

### Task 7: 创建反馈弹窗 Widget

**Files:**
- Create: `lib/widgets/feedback_dialog.dart`

- [ ] **Step 1: 实现反馈弹窗**

Write `lib/widgets/feedback_dialog.dart`:

```dart
import 'package:flutter/material.dart';
import '../services/assessment_engine.dart';
import '../services/feedback_engine.dart';

class FeedbackDialog extends StatelessWidget {
  final AssessmentResult assessment;
  final TrendType trend;
  final String trendDescription;
  final List<Map<String, dynamic>> recipes;

  const FeedbackDialog({
    super.key,
    required this.assessment,
    required this.trend,
    required this.trendDescription,
    required this.recipes,
  });

  static Future<void> show(
    BuildContext context, {
    required AssessmentResult assessment,
    required TrendType trend,
    required String trendDescription,
    required List<Map<String, dynamic>> recipes,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => FeedbackDialog(
        assessment: assessment,
        trend: trend,
        trendDescription: trendDescription,
        recipes: recipes,
      ),
    );
  }

  Color get _levelColor {
    switch (assessment.level) {
      case AssessmentLevel.normal:
        return Colors.green;
      case AssessmentLevel.highNormal:
        return Colors.orange;
      case AssessmentLevel.high:
        return Colors.red;
      case AssessmentLevel.low:
        return Colors.blue;
    }
  }

  IconData get _levelIcon {
    switch (assessment.level) {
      case AssessmentLevel.normal:
        return Icons.check_circle;
      case AssessmentLevel.highNormal:
        return Icons.info;
      case AssessmentLevel.high:
        return Icons.warning;
      case AssessmentLevel.low:
        return Icons.arrow_downward;
    }
  }

  String get _levelLabel {
    switch (assessment.level) {
      case AssessmentLevel.normal:
        return '正常';
      case AssessmentLevel.highNormal:
        return '正常高值';
      case AssessmentLevel.high:
        return '偏高';
      case AssessmentLevel.low:
        return '偏低';
    }
  }

  IconData get _trendIcon {
    switch (trend) {
      case TrendType.stable:
        return Icons.trending_flat;
      case TrendType.rising:
        return Icons.trending_up;
      case TrendType.falling:
        return Icons.trending_down;
      case TrendType.volatile:
        return Icons.swap_vert;
      case TrendType.noData:
        return Icons.trending_flat;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(_levelIcon, color: _levelColor, size: 32),
          const SizedBox(width: 10),
          Text(
            '健康反馈',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: _levelColor),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildAssessmentSection(),
            const SizedBox(height: 16),
            _buildTrendSection(),
            const SizedBox(height: 16),
            _buildRecipeSection(),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('知道了', style: TextStyle(fontSize: 18)),
        ),
      ],
    );
  }

  Widget _buildAssessmentSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _levelColor.withAlpha(25),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _levelColor.withAlpha(76)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('评估：', style: TextStyle(fontSize: 16, color: Colors.grey[600])),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: _levelColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(_levelLabel, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(assessment.message, style: const TextStyle(fontSize: 17)),
        ],
      ),
    );
  }

  Widget _buildTrendSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey[50]!,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(_trendIcon, size: 32, color: Colors.grey[700]),
          const SizedBox(width: 10),
          Expanded(
            child: Text(trendDescription, style: const TextStyle(fontSize: 16)),
          ),
        ],
      ),
    );
  }

  Widget _buildRecipeSection() {
    if (recipes.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('推荐食谱', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.green[700])),
        const SizedBox(height: 8),
        ...recipes.map((r) => _buildRecipeItem(r)),
      ],
    );
  }

  Widget _buildRecipeItem(Map<String, dynamic> recipe) {
    final tags = (recipe['tags'] as List<dynamic>).cast<String>();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green[50],
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            recipe['name'] as String,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            children: tags.map((t) => Chip(
              label: Text(t, style: const TextStyle(fontSize: 12)),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
            )).toList(),
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 2: 编译验证**

Run: `cd /c/Users/86152/StudioProjects/elderly_health_manager && flutter analyze lib/widgets/feedback_dialog.dart`
Expected: No issues found

- [ ] **Step 3: Commit**

```bash
git add lib/widgets/feedback_dialog.dart
git commit -m "feat: add FeedbackDialog widget for post-record feedback"
```

---

### Task 8: 集成反馈弹窗到 RecordPage

**Files:**
- Modify: `lib/pages/record_page.dart`

- [ ] **Step 1: 在 `_ProfilePageState` 中新增加载用户画像和反馈数据的方法**

在 `_saveRecord` 方法中，`AlertService().checkAfterSave(record)` 之后、`ScaffoldMessenger` 之前插入反馈弹窗逻辑。

替换整个 `_saveRecord` 方法的 try 块部分（从 `final storage = StorageService();` 到 `Navigator.pop(context, true);`）：

```dart
    try {
      final storage = StorageService();
      final success = await storage.saveRecord(record);

      if (!mounted) return;

      if (success) {
        debugPrint('✅ [RecordPage] 保存成功');
        AlertService().checkAfterSave(record); // fire-and-forget

        // Show feedback dialog
        await _showFeedbackIfAvailable(record);

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${_getTypeDisplayName(_selectedType)}记录已保存',
              style: const TextStyle(fontSize: 18),
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
        Navigator.pop(context, true);
      } else {
        ...
      }
```

- [ ] **Step 2: 添加 `_showFeedbackIfAvailable` 方法和所需 imports**

在 `_RecordPageState` 中添加方法：

```dart
  Future<void> _showFeedbackIfAvailable(HealthRecord record) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final age = int.tryParse(prefs.getString('profile_age') ?? '') ?? 0;
      final heightStr = prefs.getString('profile_height');
      final height = double.tryParse(heightStr ?? '');
      if (age <= 0 || !mounted) return;

      final jsonStr = await rootBundle.loadString('assets/assessment_thresholds.json');
      final engine = AssessmentEngine(jsonDecode(jsonStr) as Map<String, dynamic>);
      final assessment = engine.assessRecord(record, age, height: height);

      final records = await StorageService().getRecordsByType(record.type);
      final feedbackEngine = FeedbackEngine();
      final trend = feedbackEngine.analyzeTrend(records, 7);
      final trendDesc = feedbackEngine.describeTrend(trend, record.displayType);

      List<Map<String, dynamic>> recipes = [];
      try {
        final recipeJson = await rootBundle.loadString('assets/recipes.json');
        final allRecipes = (jsonDecode(recipeJson)['recipes'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        final diseasesStr = prefs.getString('profile_diseases') ?? '';
        final diseases = diseasesStr.split(',').where((s) => s.isNotEmpty).toList();
        recipes = feedbackEngine.matchRecipes(
          allRecipes,
          diseases: diseases,
          bpAbnormal: record.type == 'bp' && assessment.isAbnormal,
          bsAbnormal: record.type == 'bs' && assessment.isAbnormal,
        );
      } catch (_) {}

      if (mounted) {
        await FeedbackDialog.show(
          context,
          assessment: assessment,
          trend: trend,
          trendDescription: trendDesc,
          recipes: recipes,
        );
      }
    } catch (e) {
      debugPrint('❌ 反馈弹窗加载失败: $e');
    }
  }
```

- [ ] **Step 3: 在文件头部添加 imports**

```dart
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/assessment_engine.dart';
import '../services/feedback_engine.dart';
import '../widgets/feedback_dialog.dart';
```

- [ ] **Step 4: 编译验证**

Run: `cd /c/Users/86152/StudioProjects/elderly_health_manager && flutter analyze lib/pages/record_page.dart`
Expected: No issues found

- [ ] **Step 5: Commit**

```bash
git add lib/pages/record_page.dart
git commit -m "feat: integrate feedback dialog into RecordPage after save"
```

---

### Task 9: 创建首页健康建议卡片

**Files:**
- Create: `lib/widgets/health_advice_card.dart`
- Modify: `lib/pages/home_page.dart`

- [ ] **Step 1: 创建 HealthAdviceCard widget**

Write `lib/widgets/health_advice_card.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HealthAdviceCard extends StatefulWidget {
  const HealthAdviceCard({super.key});

  @override
  State<HealthAdviceCard> createState() => _HealthAdviceCardState();
}

class _HealthAdviceCardState extends State<HealthAdviceCard> {
  String? _lastAdvice;
  String? _lastRecipe;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _lastAdvice = prefs.getString('last_health_advice');
      _lastRecipe = prefs.getString('last_recipe_name');
    });
  }

  static Future<void> save(String advice, String recipeName) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_health_advice', advice);
    await prefs.setString('last_recipe_name', recipeName);
  }

  @override
  Widget build(BuildContext context) {
    if (_lastAdvice == null) return const SizedBox.shrink();

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.lightbulb, color: Colors.amber, size: 28),
                const SizedBox(width: 8),
                const Text('健康建议', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 12),
            Text(_lastAdvice!, style: const TextStyle(fontSize: 17)),
            if (_lastRecipe != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.restaurant, size: 20, color: Colors.green[700]),
                    const SizedBox(width: 6),
                    Text('推荐：$_lastRecipe', style: TextStyle(fontSize: 16, color: Colors.green[700])),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 2: 编译验证**

Run: `cd /c/Users/86152/StudioProjects/elderly_health_manager && flutter analyze lib/widgets/health_advice_card.dart`
Expected: No issues found

- [ ] **Step 3: 在 HomePage 中集成 HealthAdviceCard**

在 `lib/pages/home_page.dart` 的 `_buildHomeContent` 方法中，在 `_buildStatisticsPanel()` 调用之后、闭合 `Column` 的 `]` 之前，添加：

```dart
            const SizedBox(height: 20),
            const HealthAdviceCard(),
```

在文件头部添加 import：

```dart
import '../widgets/health_advice_card.dart';
```

- [ ] **Step 4: 在 RecordPage 保存反馈时同步写入 HealthAdviceCard**

在 `record_page.dart` 的 `_showFeedbackIfAvailable` 方法中，`FeedbackDialog.show` 之前添加：

```dart
        await HealthAdviceCard.save(assessment.message, recipes.isNotEmpty ? recipes.first['name'] as String : null);
```

- [ ] **Step 5: 编译验证**

Run: `cd /c/Users/86152/StudioProjects/elderly_health_manager && flutter analyze lib/pages/home_page.dart lib/pages/record_page.dart`
Expected: No issues found

- [ ] **Step 6: Commit**

```bash
git add lib/widgets/health_advice_card.dart lib/pages/home_page.dart lib/pages/record_page.dart
git commit -m "feat: add persistent health advice card on home page"
```

---

### Task 10: 创建 DeviceSyncService（Health Connect / HealthKit）

**Files:**
- Create: `lib/services/device_sync_service.dart`
- Modify: `lib/main.dart`

- [ ] **Step 1: 实现 DeviceSyncService**

Write `lib/services/device_sync_service.dart`:

```dart
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/health_record.dart';
import 'storage_service.dart';
import 'assessment_engine.dart';
import 'alert_service.dart';

class DeviceSyncService {
  static final DeviceSyncService _instance = DeviceSyncService._internal();
  factory DeviceSyncService() => _instance;
  DeviceSyncService._internal();

  bool _initialized = false;
  bool _isAvailable = false;
  Timer? _timer;
  static const _lastSyncKey = 'last_device_sync';

  bool get isAvailable => _isAvailable;

  Future<void> initialize() async {
    if (_initialized) return;

    try {
      _isAvailable = await _checkAvailability();
      debugPrint('📱 DeviceSyncService: Health Connect/HealthKit available = $_isAvailable');
    } catch (e) {
      debugPrint('⚠️ DeviceSyncService 初始化失败: $e');
      _isAvailable = false;
    }

    _initialized = true;

    if (_isAvailable) {
      _startPeriodicSync();
    }
  }

  Future<bool> _checkAvailability() async {
    try {
      // Attempt to invoke platform channel — on real devices with health plugin
      // this checks Health Connect APK / HealthKit availability
      const channel = MethodChannel('com.example.elderly_health_manager/health');
      final result = await channel.invokeMethod<bool>('isHealthAvailable');
      return result ?? false;
    } catch (e) {
      debugPrint('   平台通道调用失败（预期内，未配置原生端）: $e');
      return false;
    }
  }

  void _startPeriodicSync() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(minutes: 30), (_) => syncFromDevice());
  }

  Future<SyncResult> syncFromDevice() async {
    if (!_isAvailable) {
      return const SyncResult(success: false, message: '设备不支持自动采集', newRecords: 0);
    }

    debugPrint('🔄 开始从设备同步健康数据...');
    try {
      // TODO: Phase 2 — 调用 health 插件 API 实际拉取数据
      // final healthData = await HealthFactory().getHealthDataFromTypes(...);
      // 将 healthData 转换为 HealthRecord 并去重保存

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastSyncKey, DateTime.now().toIso8601String());

      debugPrint('✅ 设备同步完成');
      return const SyncResult(success: true, message: '同步完成', newRecords: 0);
    } catch (e) {
      debugPrint('❌ 设备同步失败: $e');
      return SyncResult(success: false, message: '同步失败: $e', newRecords: 0);
    }
  }

  Future<String?> getLastSyncTime() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_lastSyncKey);
  }

  void dispose() {
    _timer?.cancel();
  }
}

class SyncResult {
  final bool success;
  final String message;
  final int newRecords;
  const SyncResult({required this.success, required this.message, required this.newRecords});
}
```

- [ ] **Step 2: 在 main.dart 中初始化 DeviceSyncService**

在 `lib/main.dart` 中添加 import：

```dart
import 'services/device_sync_service.dart';
```

在 `AlertService().initialize()` 之后添加：

```dart
  await DeviceSyncService().initialize();
```

- [ ] **Step 3: 编译验证**

Run: `cd /c/Users/86152/StudioProjects/elderly_health_manager && flutter analyze lib/services/device_sync_service.dart lib/main.dart`
Expected: No issues found

- [ ] **Step 4: Commit**

```bash
git add lib/services/device_sync_service.dart lib/main.dart
git commit -m "feat: add DeviceSyncService with Health Connect/HealthKit stub"
```

---

### Task 11: 首次进入引导弹窗

**Files:**
- Modify: `lib/pages/home_page.dart`

- [ ] **Step 1: 在 HomePage 添加首次引导逻辑**

在 `_HomePageState` 中添加方法，在 `initState` 中 `addPostFrameCallback` 回调里调用：

```dart
  Future<void> _showProfileGuideIfNeeded() async {
    final prefs = await SharedPreferences.getInstance();
    final hasSeenGuide = prefs.getBool('profile_guide_shown') ?? false;
    if (hasSeenGuide) return;

    final age = prefs.getString('profile_age') ?? '';
    final height = prefs.getString('profile_height') ?? '';
    if (age.isNotEmpty && height.isNotEmpty) {
      await prefs.setBool('profile_guide_shown', true);
      return;
    }

    if (mounted) {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('完善个人信息', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          content: const Text(
            '为了给您更准确的健康评估，建议完善年龄、身高等信息。\n\n您可以稍后在"我的"页面中修改。',
            style: TextStyle(fontSize: 18),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
              },
              child: const Text('稍后再说', style: TextStyle(fontSize: 18)),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                setState(() => _currentIndex = 2); // 切换到"我的"页面
              },
              child: const Text('去完善', style: TextStyle(fontSize: 18)),
            ),
          ],
        ),
      );
      await prefs.setBool('profile_guide_shown', true);
    }
  }
```

在 `initState` 的 `addPostFrameCallback` 中已有 `_loadStatistics()`，在其后添加对 `_showProfileGuideIfNeeded` 的调用。将回调替换为：

```dart
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadStatistics();
      _showProfileGuideIfNeeded();
    });
```

在文件头部添加 import：

```dart
import 'package:shared_preferences/shared_preferences.dart';
```

- [ ] **Step 2: 编译验证**

Run: `cd /c/Users/86152/StudioProjects/elderly_health_manager && flutter analyze lib/pages/home_page.dart`
Expected: No issues found

- [ ] **Step 3: 运行全部测试**

Run: `cd /c/Users/86152/StudioProjects/elderly_health_manager && flutter test`
Expected: 全部 PASS

- [ ] **Step 4: Commit**

```bash
git add lib/pages/home_page.dart
git commit -m "feat: add first-launch profile completion guide dialog"
```

---

### Task 12: 最终验证与集成测试

- [ ] **Step 1: 运行完整静态分析**

Run: `cd /c/Users/86152/StudioProjects/elderly_health_manager && flutter analyze`
Expected: No issues found

- [ ] **Step 2: 运行全部测试**

Run: `cd /c/Users/86152/StudioProjects/elderly_health_manager && flutter test`
Expected: 全部 PASS

- [ ] **Step 3: 尝试 Debug 构建**

Run: `cd /c/Users/86152/StudioProjects/elderly_health_manager && flutter build apk --debug`
Expected: BUILD SUCCESSFUL

- [ ] **Step 4: Commit**

```bash
git add -A
git commit -m "chore: final integration validation, all tests pass"
```