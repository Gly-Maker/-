import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_profile.dart';

class ProfileEditPage extends StatefulWidget {
  final String name;
  final String age;
  final Gender gender;
  final String height;
  final String diseases;
  final String dietPref;

  const ProfileEditPage({
    super.key,
    required this.name,
    required this.age,
    required this.gender,
    required this.height,
    required this.diseases,
    required this.dietPref,
  });

  @override
  State<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<ProfileEditPage> {
  late final TextEditingController _nameController;
  late final TextEditingController _ageController;
  late final TextEditingController _heightController;
  late final TextEditingController _diseasesController;
  late final TextEditingController _dietController;
  late Gender _gender;

  static const _keyName = 'profile_name';
  static const _keyAge = 'profile_age';
  static const _keyGender = 'profile_gender';
  static const _keyHeight = 'profile_height';
  static const _keyDiseases = 'profile_diseases';
  static const _keyDietPref = 'profile_diet';

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.name);
    _ageController = TextEditingController(text: widget.age);
    _heightController = TextEditingController(text: widget.height);
    _diseasesController = TextEditingController(text: widget.diseases);
    _dietController = TextEditingController(text: widget.dietPref);
    _gender = widget.gender;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _heightController.dispose();
    _diseasesController.dispose();
    _dietController.dispose();
    super.dispose();
  }

  Future<void> _saveAll() async {
    final ageText = _ageController.text.trim();
    if (ageText.isNotEmpty) {
      final age = int.tryParse(ageText);
      if (age == null || age < 1 || age > 120) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('请输入1-120之间的年龄', style: TextStyle(fontSize: 18)),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyName, _nameController.text.trim());
    await prefs.setString(_keyAge, _ageController.text.trim());
    await prefs.setString(_keyHeight, _heightController.text.trim());
    await prefs.setString(_keyDiseases, _diseasesController.text.trim());
    await prefs.setString(_keyDietPref, _dietController.text.trim());
    await prefs.setString(_keyGender, _gender.name);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('健康资料已保存', style: TextStyle(fontSize: 18)),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('健康资料', style: TextStyle(fontSize: 24)),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    TextField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: '姓名',
                        hintText: '请输入您的姓名',
                        prefixIcon: const Icon(Icons.badge),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      style: const TextStyle(fontSize: 18, color: Colors.black87),
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _ageController,
                      decoration: InputDecoration(
                        labelText: '年龄',
                        hintText: '请输入您的年龄',
                        prefixIcon: const Icon(Icons.cake),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      style: const TextStyle(fontSize: 18, color: Colors.black87),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<Gender>(
                      value: _gender,
                      decoration: InputDecoration(
                        labelText: '性别',
                        prefixIcon: const Icon(Icons.people),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      style: const TextStyle(fontSize: 18, color: Colors.black87),
                      items: const [
                        DropdownMenuItem(value: Gender.male, child: Text('男', style: TextStyle(fontSize: 18, color: Colors.black87))),
                        DropdownMenuItem(value: Gender.female, child: Text('女', style: TextStyle(fontSize: 18, color: Colors.black87))),
                      ],
                      onChanged: (v) { if (v != null) _gender = v; },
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
                      style: const TextStyle(fontSize: 18, color: Colors.black87),
                      keyboardType: TextInputType.number,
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
                      style: const TextStyle(fontSize: 18, color: Colors.black87),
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
                      style: const TextStyle(fontSize: 18, color: Colors.black87),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _saveAll,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                          textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('保存'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}