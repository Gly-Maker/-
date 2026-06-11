import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_profile.dart';
import '../services/storage_service.dart';
import '../services/auth_service.dart';
import '../services/sync_service.dart';
import 'debug_storage.dart';
import 'login_page.dart';
import 'family_dashboard_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({Key? key}) : super(key: key);

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  bool _notificationsEnabled = true;
  bool _isLoading = true;
  bool _isEditing = false;

  final TextEditingController _heightController = TextEditingController();
  final TextEditingController _diseasesController = TextEditingController();
  final TextEditingController _dietController = TextEditingController();
  Gender _gender = Gender.male;

  static const _keyName = 'profile_name';
  static const _keyAge = 'profile_age';
  static const _keyNotification = 'notification_enabled';
  static const _keyGender = 'profile_gender';
  static const _keyHeight = 'profile_height';
  static const _keyDiseases = 'profile_diseases';
  static const _keyDietPref = 'profile_diet';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadProfile());
  }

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

  Future<void> _saveAll() async {
    // 年龄校验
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

    setState(() => _isEditing = false);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('健康资料已保存', style: TextStyle(fontSize: 18)),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _toggleNotifications(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyNotification, value);
    setState(() => _notificationsEnabled = value);
  }

  Future<void> _enterFamilyView() async {
    final prefs = await SharedPreferences.getInstance();
    const familyPinKey = 'family_pin';
    final storedPin = prefs.getString(familyPinKey) ?? '1234';

    final pin = await _showPinDialog();
    if (pin == null || pin.isEmpty) return;

    if (pin == storedPin) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const FamilyDashboardPage()),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('密码错误', style: TextStyle(fontSize: 18)), backgroundColor: Colors.red),
      );
    }
  }

  Future<String?> _showPinDialog() async {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('家属验证', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: controller,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          textAlign: TextAlign.center,
          autofocus: true,
          style: const TextStyle(fontSize: 28, letterSpacing: 8),
          decoration: InputDecoration(
            hintText: '••••',
            counterText: '',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消', style: TextStyle(fontSize: 18)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('确认', style: TextStyle(fontSize: 18)),
          ),
        ],
      ),
    );
  }

  Future<void> _syncNow() async {
    if (!AuthService().isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先登录后再同步', style: TextStyle(fontSize: 18))),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('正在同步...', style: TextStyle(fontSize: 18)), duration: Duration(seconds: 1)),
    );

    final result = await SyncService().fullSync();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message, style: const TextStyle(fontSize: 18)),
          backgroundColor: result.success ? Colors.green : Colors.red,
        ),
      );
    }
  }

  Future<void> _logout() async {
    await AuthService().logout();
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => LoginPage(onLoginSuccess: () {})),
        (route) => false,
      );
    }
  }

  Future<void> _clearAllData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认清空', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        content: const Text(
          '将删除所有健康记录数据，此操作不可撤销。',
          style: TextStyle(fontSize: 18),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消', style: TextStyle(fontSize: 18)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('确认清空', style: TextStyle(fontSize: 18)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await StorageService().clearAllRecords();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('所有记录已清空', style: TextStyle(fontSize: 18)),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('清空失败: $e', style: const TextStyle(fontSize: 18)),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('健康数据', style: TextStyle(fontSize: 24)),
        centerTitle: true,
        actions: [
          if (!_isEditing)
            IconButton(
              icon: const Icon(Icons.edit, size: 26),
              tooltip: '编辑资料',
              onPressed: () => setState(() => _isEditing = true),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            _buildProfileCard(),
            const SizedBox(height: 24),
            _buildSettingsSection(),
            const SizedBox(height: 24),
            _buildAboutSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: Colors.blue[50],
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.person, size: 44, color: Colors.blue[300]),
            ),
            const SizedBox(height: 16),
            if (_isEditing) ...[
              _buildEditableFields(),
              const SizedBox(height: 20),
              _buildSaveButton(),
            ] else ...[
              _buildReadOnlyFields(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildReadOnlyFields() {
    final name = _nameController.text.isNotEmpty ? _nameController.text : '未填写';
    final age = _ageController.text.isNotEmpty ? '${_ageController.text} 岁' : '未填写';
    final genderLabel = _gender == Gender.male ? '男' : '女';
    final height = _heightController.text.isNotEmpty ? '${_heightController.text} cm' : '未填写';
    final diseases = _diseasesController.text.isNotEmpty ? _diseasesController.text : '无';
    final diet = _dietController.text.isNotEmpty ? _dietController.text : '无';

    return Column(
      children: [
        _buildInfoRow(Icons.badge, '姓名', name),
        const Divider(height: 24),
        _buildInfoRow(Icons.cake, '年龄', age),
        const Divider(height: 24),
        _buildInfoRow(Icons.people, '性别', genderLabel),
        const Divider(height: 24),
        _buildInfoRow(Icons.height, '身高', height),
        const Divider(height: 24),
        _buildInfoRow(Icons.medical_services, '疾病标签', diseases),
        const Divider(height: 24),
        _buildInfoRow(Icons.restaurant, '饮食偏好', diet),
      ],
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: Colors.grey[600], size: 24),
        const SizedBox(width: 12),
        Text(
          '$label：',
          style: TextStyle(fontSize: 17, color: Colors.grey[600]),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }

  Widget _buildEditableFields() {
    return Column(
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
      ],
    );
  }

  Widget _buildSaveButton() {
    return SizedBox(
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
    );
  }

  Widget _buildSettingsSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('设置', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('健康提醒通知', style: TextStyle(fontSize: 18)),
              subtitle: const Text('血压血糖异常时推送提醒', style: TextStyle(fontSize: 14)),
              value: _notificationsEnabled,
              onChanged: _toggleNotifications,
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.family_restroom, color: Colors.teal),
              title: const Text('家属关怀', style: TextStyle(fontSize: 18)),
              subtitle: const Text('家属远程查看健康数据', style: TextStyle(fontSize: 14)),
              trailing: const Icon(Icons.chevron_right),
              onTap: _enterFamilyView,
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.sync, color: Colors.blue),
              title: Text(
                AuthService().isLoggedIn ? '数据同步（已登录）' : '数据同步（未登录）',
                style: const TextStyle(fontSize: 18),
              ),
              subtitle: const Text('上传本地记录并下载远端数据', style: TextStyle(fontSize: 14)),
              onTap: _syncNow,
            ),
            const Divider(),
            Builder(builder: (ctx) {
              final loggedIn = AuthService().isLoggedIn;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(loggedIn ? Icons.logout : Icons.login, color: Colors.blue),
                title: Text(
                  loggedIn ? '退出登录' : '登录/注册',
                  style: TextStyle(fontSize: 18, color: loggedIn ? Colors.red : null),
                ),
                subtitle: Text(
                  loggedIn ? '当前: ${AuthService().username}' : '登录后可同步数据到云端',
                  style: const TextStyle(fontSize: 14),
                ),
                onTap: loggedIn
                    ? _logout
                    : () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => LoginPage(onLoginSuccess: () => setState(() {}))),
                        );
                      },
              );
            }),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.delete_forever, color: Colors.red),
              title: const Text('清空所有记录', style: TextStyle(fontSize: 18, color: Colors.red)),
              subtitle: const Text('删除全部健康数据', style: TextStyle(fontSize: 14)),
              onTap: _clearAllData,
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.bug_report, color: Colors.grey),
              title: const Text('存储调试', style: TextStyle(fontSize: 18)),
              subtitle: const Text('查看原始存储数据', style: TextStyle(fontSize: 14)),
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const DebugStoragePage()));
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAboutSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('关于', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('版本', style: TextStyle(fontSize: 18)),
              subtitle: Text('2.0.0', style: TextStyle(fontSize: 16)),
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('健康管家', style: TextStyle(fontSize: 18)),
              subtitle: const Text(
                '专为老年人设计的健康数据管理应用，帮助您便捷记录血压、血糖、体重等健康指标，并提供智能预警和趋势图表。',
                style: TextStyle(fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
