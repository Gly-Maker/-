import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_profile.dart';
import '../services/storage_service.dart';
import '../services/auth_service.dart';
import '../services/sync_service.dart';
import 'debug_storage.dart';
import 'login_page.dart';
import 'family_dashboard_page.dart';
import 'profile_edit_page.dart';
import 'family_bind_page.dart';
import 'device_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({Key? key}) : super(key: key);

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  static const _keyName = 'profile_name';
  static const _keyAge = 'profile_age';
  static const _keyGender = 'profile_gender';
  static const _keyHeight = 'profile_height';
  static const _keyDiseases = 'profile_diseases';
  static const _keyDietPref = 'profile_diet';
  static const _keyAvatar = 'profile_avatar';
  static const _keyNotification = 'notification_enabled';

  String _name = '';
  String _age = '';
  Gender _gender = Gender.male;
  String _height = '';
  String _diseases = '';
  String _dietPref = '';
  String? _avatarPath;
  bool _notificationsEnabled = true;
  bool _isLoading = true;

  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadProfile());
  }

  Future<void> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _name = prefs.getString(_keyName) ?? '';
      _age = prefs.getString(_keyAge) ?? '';
      _height = prefs.getString(_keyHeight) ?? '';
      _diseases = prefs.getString(_keyDiseases) ?? '';
      _dietPref = prefs.getString(_keyDietPref) ?? '';
      _gender = prefs.getString(_keyGender) == 'female' ? Gender.female : Gender.male;
      _avatarPath = prefs.getString(_keyAvatar);
      _notificationsEnabled = prefs.getBool(_keyNotification) ?? true;
      _isLoading = false;
    });
  }

  Future<void> _pickAvatar() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 400, maxHeight: 400);
    if (picked != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyAvatar, picked.path);
      setState(() => _avatarPath = picked.path);
    }
  }

  Future<void> _openEditPage() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileEditPage(
          name: _name,
          age: _age,
          gender: _gender,
          height: _height,
          diseases: _diseases,
          dietPref: _dietPref,
        ),
      ),
    );

    if (result == true) {
      await _loadProfile();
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
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('我的', style: TextStyle(fontSize: 24)),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            _buildProfileHeader(),
            const SizedBox(height: 16),
            _buildHealthDataEntry(),
            const SizedBox(height: 16),
            _buildSettingsSection(),
            const SizedBox(height: 16),
            _buildAboutSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileHeader() {
    final displayName = _name.isNotEmpty ? _name : '未设置';
    final genderLabel = _gender == Gender.male ? '男' : '女';
    final ageSuffix = _age.isNotEmpty ? '$_age岁' : '';
    final subtitle = [ageSuffix, genderLabel].where((s) => s.isNotEmpty).join(' · ');

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
        child: Column(
          children: [
            GestureDetector(
              onTap: _pickAvatar,
              child: CircleAvatar(
                radius: 44,
                backgroundColor: Colors.blue[50],
                backgroundImage: _avatarPath != null ? FileImage(File(_avatarPath!)) : null,
                child: _avatarPath == null
                    ? Icon(Icons.person, size: 44, color: Colors.blue[300])
                    : null,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              displayName,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            if (subtitle.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(fontSize: 16, color: Colors.grey[600]),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHealthDataEntry() {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        leading: const Icon(Icons.assignment, color: Colors.blue, size: 28),
        title: const Text('健康资料', style: TextStyle(fontSize: 18)),
        subtitle: const Text('姓名、年龄、身高、疾病标签、饮食偏好', style: TextStyle(fontSize: 14)),
        trailing: const Icon(Icons.chevron_right),
        onTap: _openEditPage,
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
              leading: const Icon(Icons.contacts, color: Colors.blue),
              title: const Text('家属绑定', style: TextStyle(fontSize: 18)),
              subtitle: const Text('绑定家属邮箱，异常时邮件通知', style: TextStyle(fontSize: 14)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const FamilyBindPage()));
              },
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.devices, color: Colors.blue),
              title: const Text('设备管理', style: TextStyle(fontSize: 18)),
              subtitle: const Text('Health Connect · 蓝牙手环 · HealthKit', style: TextStyle(fontSize: 14)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const DevicePage()));
              },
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