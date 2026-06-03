import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/health_record.dart';
import 'storage_service.dart';

class AlertService {
  static final AlertService _instance = AlertService._internal();
  factory AlertService() => _instance;
  AlertService._internal();

  final StorageService _storage = StorageService();
  final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  // Thresholds
  static const double bpSystolicHigh = 140;
  static const double bpDiastolicHigh = 90;
  static const double bpSystolicLow = 90;
  static const double bpDiastolicLow = 60;
  static const double bsHigh = 7.0;
  static const double bsLow = 3.9;

  static const int consecutiveThreshold = 2; // alert after N consecutive abnormal readings

  Future<void> initialize() async {
    if (_initialized) return;

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notifications.initialize(settings);
    _initialized = true;
    debugPrint('🔔 AlertService 初始化完成');
  }

  /// Check and alert after saving a new record
  Future<void> checkAfterSave(HealthRecord newRecord) async {
    if (!_initialized) {
      debugPrint('⚠️ AlertService 未初始化，跳过检查');
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool('notification_enabled') ?? true;
    if (!enabled) {
      debugPrint('🔕 通知已关闭，跳过预警检查');
      return;
    }

    final records = await _storage.getRecordsByType(newRecord.type);
    records.sort((a, b) => b.recordTime.compareTo(a.recordTime));

    switch (newRecord.type) {
      case 'bp':
        _checkBp(records);
      case 'bs':
        _checkBs(records);
    }
    // weight has no alert threshold
  }

  void _checkBp(List<HealthRecord> records) {
    int consecutiveHigh = 0;
    int consecutiveLow = 0;

    for (final r in records) {
      if (r.value1 >= bpSystolicHigh || (r.value2 != null && r.value2! >= bpDiastolicHigh)) {
        consecutiveHigh++;
        consecutiveLow = 0;
      } else if (r.value1 <= bpSystolicLow || (r.value2 != null && r.value2! <= bpDiastolicLow)) {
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
          body: '最近$consecutiveHigh次血压均偏高（收缩压≥$bpSystolicHigh 或 舒张压≥$bpDiastolicHigh），'
              '建议休息片刻后复测，如持续偏高请就医咨询。',
        );
        break;
      }
      if (consecutiveLow >= consecutiveThreshold) {
        _showNotification(
          id: 2,
          title: '血压偏低提醒',
          body: '最近$consecutiveLow次血压均偏低（收缩压≤$bpSystolicLow 或 舒张压≤$bpDiastolicLow），'
              '请注意休息，如有头晕等症状请及时就医。',
        );
        break;
      }
    }
  }

  void _checkBs(List<HealthRecord> records) {
    int consecutiveHigh = 0;
    int consecutiveLow = 0;

    for (final r in records) {
      if (r.value1 >= bsHigh) {
        consecutiveHigh++;
        consecutiveLow = 0;
      } else if (r.value1 <= bsLow) {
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
          body: '最近$consecutiveHigh次血糖均偏高（≥$bsHigh mmol/L），建议控制饮食并复测，如持续偏高请就医。',
        );
        break;
      }
      if (consecutiveLow >= consecutiveThreshold) {
        _showNotification(
          id: 4,
          title: '血糖偏低提醒',
          body: '最近$consecutiveLow次血糖均偏低（≤$bsLow mmol/L），请注意补充糖分，如有不适请及时就医。',
        );
        break;
      }
    }
  }

  Future<void> _showNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    try {
      const androidDetails = AndroidNotificationDetails(
        'health_alerts',
        '健康提醒',
        channelDescription: '血压、血糖等健康数据异常提醒',
        importance: Importance.high,
        priority: Priority.high,
      );
      const iosDetails = DarwinNotificationDetails();
      const details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _notifications.show(id, title, body, details);
      debugPrint('🔔 已发送通知: $title');
    } catch (e) {
      debugPrint('❌ 发送通知失败: $e');
    }
  }
}