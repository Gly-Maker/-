import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DebugStoragePage extends StatelessWidget {
  const DebugStoragePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('存储调试页面')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _loadStorageInfo(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data!;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('🔑 所有存储键: ${data['keys']}', style: const TextStyle(fontSize: 18)),
                const SizedBox(height: 20),
                const Text('📦 健康记录数据:', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                Text('${data['healthRecords']}', style: const TextStyle(fontSize: 16)),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('返回'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<Map<String, dynamic>> _loadStorageInfo() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys();
    final records = prefs.getStringList('health_records') ?? [];
    return {
      'keys': keys.toString(),
      'healthRecords': records,
    };
  }
}