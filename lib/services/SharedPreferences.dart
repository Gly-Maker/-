import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class DebugStoragePage extends StatefulWidget {
  const DebugStoragePage({Key? key}) : super(key: key);

  @override
  State<DebugStoragePage> createState() => _DebugStoragePageState();
}

class _DebugStoragePageState extends State<DebugStoragePage> {
  Map<String, dynamic> _storageContent = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStorage();
  }

  Future<void> _loadStorage() async {
    debugPrint('🕵️ 开始深度调试 SharedPreferences...');
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys();
      debugPrint('  找到存储键: $keys');

      final Map<String, dynamic> content = {};
      for (final key in keys) {
        final value = prefs.get(key);
        content[key] = value;
        debugPrint('  🔑 键: "$key"');
        debugPrint('    类型: ${value.runtimeType}');
        debugPrint('    值: $value');
      }

      setState(() {
        _storageContent = content;
        _isLoading = false;
      });

      // 特别检查 health_records
      if (content.containsKey('health_records')) {
        debugPrint('🎯 发现目标键 `health_records`');
        final records = content['health_records'];
        if (records is List<String>) {
          debugPrint('  类型验证通过: List<String>');
          debugPrint('  列表长度: ${records.length}');
          for (int i = 0; i < records.length; i++) {
            debugPrint('  --- 记录 $i ---');
            debugPrint('  长度: ${records[i].length} 字符');
            debugPrint('  内容: ${records[i]}');
            try {
              final jsonMap = jsonDecode(records[i]);
              debugPrint('  JSON解析成功，字段: ${jsonMap.keys}');
              debugPrint('  id类型: ${jsonMap['id'].runtimeType}, 值: ${jsonMap['id']}');
            } catch (e) {
              debugPrint('  ❌ JSON解析失败: $e');
            }
          }
        } else {
          debugPrint('❌ 类型不匹配！期望 List<String>，实际是 ${records.runtimeType}');
        }
      } else {
        debugPrint('⚠️  未找到目标键 `health_records`，数据可能未保存或键名错误。');
      }
    } catch (e) {
      debugPrint('❌ 加载存储数据失败: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _clearStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      debugPrint('🧹 已清空所有存储数据');
      await _loadStorage(); // 重新加载
    } catch (e) {
      debugPrint('❌ 清空存储失败: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('存储调试器'), centerTitle: true),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('📦 SharedPreferences 原始数据', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            ..._storageContent.entries.map((entry) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('🔑 ${entry.key}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 5),
                      Text('类型: ${entry.value.runtimeType}', style: const TextStyle(color: Colors.grey)),
                      const SizedBox(height: 5),
                      Text('值: ${entry.value}', style: const TextStyle(fontFamily: 'monospace')),
                    ],
                  ),
                ),
              );
            }).toList(),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _loadStorage,
                    icon: const Icon(Icons.refresh),
                    label: const Text('重新加载'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _clearStorage,
                    icon: const Icon(Icons.delete_forever),
                    label: const Text('清空存储'),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Text('💡 调试指引:', style: TextStyle(fontWeight: FontWeight.bold)),
            const Text('1. 检查 `health_records` 键是否存在。'),
            const Text('2. 检查其值是否为 List<String> 类型。'),
            const Text('3. 检查列表中的每个字符串是否为有效的JSON。'),
            const Text('4. 核对JSON中的 `id` 字段类型是否与模型定义匹配。'),
          ],
        ),
      ),
    );
  }
}
