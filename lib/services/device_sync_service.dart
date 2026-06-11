import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:health/health.dart' as health_plugin;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/health_record.dart';
import 'storage_service.dart';
import 'alert_service.dart';
import 'ble_device_interface.dart';

class DeviceSyncService {
  static final DeviceSyncService _instance = DeviceSyncService._internal();
  factory DeviceSyncService() => _instance;
  DeviceSyncService._internal();

  bool _initialized = false;
  bool _isAvailable = false;
  Timer? _timer;
  BleDeviceInterface? _bleDevice;
  StreamSubscription<HealthRecord>? _bleSubscription;
  static const _lastSyncKey = 'last_device_sync';

  bool get isAvailable => _isAvailable;
  bool get hasBleDevice => _bleDevice != null;

  /// 注入蓝牙设备实现（可选）
  /// 如果提供了蓝牙设备，同步服务会优先从蓝牙获取实时数据
  void setBleDevice(BleDeviceInterface? device) {
    _bleDevice = device;
    debugPrint('📱 DeviceSyncService: BLE device ${device != null ? "已配置" : "已移除"}');
  }

  Future<void> initialize() async {
    if (_initialized) return;

    try {
      final health = health_plugin.Health();
      await health.configure();
      _isAvailable = await health.isHealthConnectAvailable();
      debugPrint('📱 DeviceSyncService: Health Connect available = $_isAvailable');
    } catch (e) {
      debugPrint('⚠️ DeviceSyncService: Health Connect 检测失败: $e');
      _isAvailable = false;
    }

    _initialized = true;

    if (_isAvailable) {
      _startPeriodicSync();
    }

    // 如果配置了蓝牙设备，启动实时监测
    if (_bleDevice != null) {
      _startBleMonitoring();
    }
  }

  void _startPeriodicSync() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(minutes: 30), (_) => syncFromDevice());
    debugPrint('🔄 DeviceSyncService: 已启动每30分钟定时同步');
  }

  /// 为蓝牙设备的健康数据流设置监听
  void _startBleMonitoring() {
    final device = _bleDevice;
    if (device == null) return;

    _bleSubscription?.cancel();
    _bleSubscription = device.healthDataStream.listen(
      (record) => _onBleDataReceived(record),
      onError: (error) => debugPrint('❌ BLE数据流错误: $error'),
      cancelOnError: false,
    );
  }

  void _onBleDataReceived(HealthRecord record) async {
    debugPrint('📱 收到BLE数据: ${record.displayType} ${record.displayValue}');
    try {
      final storage = StorageService();
      await storage.saveRecord(record);
      await AlertService().checkAfterSave(record);
    } catch (e) {
      debugPrint('❌ 保存BLE数据失败: $e');
    }
  }

  /// 从 Health Connect 拉取数据
  ///
  /// 拉取过去 24 小时的血压、血糖、体重数据，去重后存入本地存储。
  Future<SyncResult> syncFromDevice() async {
    if (!_isAvailable) {
      return const SyncResult(success: false, message: '设备不支持自动采集', newRecords: 0);
    }

    debugPrint('🔄 DeviceSyncService: 开始从 Health Connect 同步...');
    try {
      final health = health_plugin.Health();
      await health.configure();

      final types = [
        health_plugin.HealthDataType.BLOOD_PRESSURE_SYSTOLIC,
        health_plugin.HealthDataType.BLOOD_PRESSURE_DIASTOLIC,
        health_plugin.HealthDataType.BLOOD_GLUCOSE,
        health_plugin.HealthDataType.WEIGHT,
      ];

      // 请求读取权限
      final requested = await health.requestAuthorization(
        types,
        permissions: [health_plugin.HealthDataAccess.READ],
      );

      if (!requested) {
        return const SyncResult(success: false, message: '健康数据权限未授权', newRecords: 0);
      }

      final now = DateTime.now();
      final yesterday = now.subtract(const Duration(hours: 24));

      // 获取现有记录的ID集合，用于去重
      final existingRecords = await StorageService().getAllRecords();
      final existingTimestamps = existingRecords
          .map((r) => r.recordTime.millisecondsSinceEpoch ~/ 1000)
          .toSet();

      int newRecordsCount = 0;

      // 同步血压（收缩压 + 舒张压配对）
      final systolicData = await health.getHealthDataFromTypes(
        types: [health_plugin.HealthDataType.BLOOD_PRESSURE_SYSTOLIC],
        startTime: yesterday,
        endTime: now,
      );
      final diastolicData = await health.getHealthDataFromTypes(
        types: [health_plugin.HealthDataType.BLOOD_PRESSURE_DIASTOLIC],
        startTime: yesterday,
        endTime: now,
      );

      // 按时间配对收缩压和舒张压
      final bpPairs = _pairBloodPressure(systolicData, diastolicData);
      for (final pair in bpPairs) {
        final ts = pair['timestamp'] as int;
        if (existingTimestamps.contains(ts ~/ 1000)) continue;

        final record = HealthRecord(
          id: ts,
          type: 'bp',
          value1: (pair['systolic'] as num).toDouble(),
          value2: (pair['diastolic'] as num).toDouble(),
          unit: 'mmHg',
          recordTime: DateTime.fromMillisecondsSinceEpoch(ts),
          note: '自动采集',
        );

        await StorageService().saveRecord(record);
        await AlertService().checkAfterSave(record);
        newRecordsCount++;
      }

      // 同步血糖
      final glucoseData = await health.getHealthDataFromTypes(
        types: [health_plugin.HealthDataType.BLOOD_GLUCOSE],
        startTime: yesterday,
        endTime: now,
      );
      for (final point in glucoseData) {
        final ts = point.dateFrom.millisecondsSinceEpoch;
        if (existingTimestamps.contains(ts ~/ 1000)) continue;

        final record = HealthRecord(
          id: ts,
          type: 'bs',
          value1: (point.value as num).toDouble(),
          unit: 'mmol/L',
          recordTime: point.dateFrom,
          note: '自动采集',
        );

        await StorageService().saveRecord(record);
        await AlertService().checkAfterSave(record);
        newRecordsCount++;
      }

      // 同步体重
      final weightData = await health.getHealthDataFromTypes(
        types: [health_plugin.HealthDataType.WEIGHT],
        startTime: yesterday,
        endTime: now,
      );
      for (final point in weightData) {
        final ts = point.dateFrom.millisecondsSinceEpoch;
        if (existingTimestamps.contains(ts ~/ 1000)) continue;

        final record = HealthRecord(
          id: ts,
          type: 'weight',
          value1: (point.value as num).toDouble(),
          unit: 'kg',
          recordTime: point.dateFrom,
          note: '自动采集',
        );

        await StorageService().saveRecord(record);
        newRecordsCount++;
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastSyncKey, now.toIso8601String());

      debugPrint('✅ DeviceSyncService: 同步完成，新增 $newRecordsCount 条记录');
      return SyncResult(
        success: true,
        message: newRecordsCount > 0 ? '同步完成，新增 $newRecordsCount 条记录' : '同步完成，无新数据',
        newRecords: newRecordsCount,
      );
    } catch (e) {
      debugPrint('❌ DeviceSyncService: 同步失败: $e');
      return SyncResult(success: false, message: '同步失败: $e', newRecords: 0);
    }
  }

  /// 将 Health Connect 的收缩压和舒张压数据按时间戳配对
  ///
  /// 配对逻辑：两个读数的时间差在 ±2 分钟内视为同一组血压数据
  List<Map<String, dynamic>> _pairBloodPressure(
    List<health_plugin.HealthDataPoint> systolic,
    List<health_plugin.HealthDataPoint> diastolic,
  ) {
    final pairs = <Map<String, dynamic>>[];
    const maxGapMs = 2 * 60 * 1000; // 2分钟

    final usedDiastolic = <int>{};

    for (final s in systolic) {
      final sTs = s.dateFrom.millisecondsSinceEpoch;
      health_plugin.HealthDataPoint? bestMatch;
      int bestGap = maxGapMs + 1;
      int bestIdx = -1;

      for (int i = 0; i < diastolic.length; i++) {
        if (usedDiastolic.contains(i)) continue;
        final d = diastolic[i];
        final gap = (d.dateFrom.millisecondsSinceEpoch - sTs).abs();
        if (gap < bestGap) {
          bestGap = gap;
          bestMatch = d;
          bestIdx = i;
        }
      }

      if (bestMatch != null && bestGap <= maxGapMs) {
        usedDiastolic.add(bestIdx);
        pairs.add({
          'timestamp': sTs,
          'systolic': s.value,
          'diastolic': bestMatch.value,
        });
      }
    }

    return pairs;
  }

  Future<String?> getLastSyncTime() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_lastSyncKey);
  }

  void dispose() {
    _timer?.cancel();
    _bleSubscription?.cancel();
  }
}

class SyncResult {
  final bool success;
  final String message;
  final int newRecords;
  const SyncResult({required this.success, required this.message, required this.newRecords});
}