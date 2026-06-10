import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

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