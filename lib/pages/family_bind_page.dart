import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import '../models/family_contact.dart';

class FamilyBindPage extends StatefulWidget {
  const FamilyBindPage({super.key});

  @override
  State<FamilyBindPage> createState() => _FamilyBindPageState();
}

class _FamilyBindPageState extends State<FamilyBindPage> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  List<FamilyContact> _contacts = [];
  bool _isLoading = true;
  String? _errorMsg;

  static const _keyUserId = 'user_id';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadContacts());
  }

  Future<String> _getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserId) ?? 'default_user';
  }

  Future<void> _loadContacts() async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });

    try {
      final userId = await _getUserId();
      final url = Uri.parse('${ApiConfig.url(ApiConfig.familyListPath)}?user_id=$userId');
      final response = await http.get(url).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final list = (data['contacts'] as List<dynamic>)
            .map((e) => FamilyContact.fromJson(e as Map<String, dynamic>))
            .toList();
        setState(() {
          _contacts = list;
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMsg = '加载失败';
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMsg = '无法连接后端服务，请确认后端已启动';
      });
    }
  }

  Future<void> _bind() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();

    if (name.isEmpty || phone.isEmpty) {
      _showSnack('请填写姓名和手机号', Colors.red);
      return;
    }
    if (phone.length != 11 || !RegExp(r'^1\d{10}$').hasMatch(phone)) {
      _showSnack('请输入正确的11位手机号', Colors.red);
      return;
    }
    if (_contacts.length >= 5) {
      _showSnack('最多绑定5位家属', Colors.red);
      return;
    }
    if (_contacts.any((c) => c.phone == phone)) {
      _showSnack('该手机号已绑定', Colors.red);
      return;
    }

    try {
      final userId = await _getUserId();
      final url = Uri.parse(ApiConfig.url(ApiConfig.familyBindPath));
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'user_id': userId,
          'name': name,
          'phone': phone,
        }),
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        _nameController.clear();
        _phoneController.clear();
        _showSnack('绑定成功', Colors.green);
        await _loadContacts();
      } else {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        _showSnack(data['detail'] ?? '绑定失败', Colors.red);
      }
    } catch (e) {
      _showSnack('无法连接后端服务', Colors.red);
    }
  }

  Future<void> _unbind(FamilyContact contact) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认解绑', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        content: Text('确定要解绑 ${contact.name} (${contact.phone}) 吗？', style: const TextStyle(fontSize: 18)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消', style: TextStyle(fontSize: 18))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('解绑', style: TextStyle(fontSize: 18)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final userId = await _getUserId();
      final url = Uri.parse(ApiConfig.url(ApiConfig.familyUnbindPath));
      final response = await http.delete(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'user_id': userId,
          'contact_id': contact.id,
        }),
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        _showSnack('已解绑', Colors.green);
        await _loadContacts();
      } else {
        _showSnack('解绑失败', Colors.red);
      }
    } catch (e) {
      _showSnack('无法连接后端服务', Colors.red);
    }
  }

  void _showSnack(String msg, Color color) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg, style: const TextStyle(fontSize: 18)), backgroundColor: color),
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('家属绑定', style: TextStyle(fontSize: 24)),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildAddForm(),
            const SizedBox(height: 24),
            _buildContactList(),
          ],
        ),
      ),
    );
  }

  Widget _buildAddForm() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('添加家属', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 14),
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: '家属姓名',
                hintText: '请输入家属姓名',
                prefixIcon: const Icon(Icons.person),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              style: const TextStyle(fontSize: 18, color: Colors.black87),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phoneController,
              decoration: InputDecoration(
                labelText: '手机号',
                hintText: '请输入11位手机号',
                prefixIcon: const Icon(Icons.phone_android),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              style: const TextStyle(fontSize: 18, color: Colors.black87),
              keyboardType: TextInputType.phone,
              maxLength: 11,
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _bind,
                icon: const Icon(Icons.add),
                label: const Text('绑定', style: TextStyle(fontSize: 18)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContactList() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMsg != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(_errorMsg!, style: TextStyle(fontSize: 16, color: Colors.grey[600]), textAlign: TextAlign.center),
        ),
      );
    }

    if (_contacts.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: [
              Icon(Icons.people_outline, size: 48, color: Colors.grey[300]),
              const SizedBox(height: 12),
              const Text('暂未绑定家属', style: TextStyle(fontSize: 18, color: Colors.grey)),
              const SizedBox(height: 4),
              const Text('绑定后，异常数据会以短信通知家属', style: TextStyle(fontSize: 14, color: Colors.grey)),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('已绑定 ${_contacts.length}/5 位', style: TextStyle(fontSize: 16, color: Colors.grey[600])),
        const SizedBox(height: 8),
        ..._contacts.map((c) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text(c.name, style: const TextStyle(fontSize: 18)),
                subtitle: Text(c.phone, style: const TextStyle(fontSize: 15)),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () => _unbind(c),
                ),
              ),
            )),
      ],
    );
  }
}