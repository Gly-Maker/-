import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/health_record.dart';
import 'storage_service.dart';
import 'assessment_engine.dart';
import 'sms_alert_service.dart';

class AlertService {
  static final AlertService _instance = AlertService._internal();
  factory AlertService() => _instance;
  AlertService._internal();

  final StorageService _storage = StorageService();
  final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();

  AssessmentEngine? _engine;

  Future<AssessmentEngine> _getEngine() async {
    if (_engine != null) return _engine!;
    final jsonStr = await rootBundle.loadString('assets/assessment_thresholds.json');
    _engine = AssessmentEngine(jsonDecode(jsonStr) as Map<String, dynamic>);
    return _engine!;
  }

  bool _initialized = false;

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
        await _checkBp(records);
      case 'bs':
        await _checkBs(records);
    }
    // weight has no alert threshold
  }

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
        _sendFamilySms('血压偏高', '${r.value1.toInt()}/${r.value2?.toInt() ?? "--"} mmHg', r.recordTime.toIso8601String());
        break;
      }
      if (consecutiveLow >= consecutiveThreshold) {
        _showNotification(
          id: 2,
          title: '血压偏低提醒',
          body: '最近$consecutiveLow次血压均偏低，请注意休息，如有头晕等症状请及时就医。',
        );
        _sendFamilySms('血压偏低', '${r.value1.toInt()}/${r.value2?.toInt() ?? "--"} mmHg', r.recordTime.toIso8601String());
        break;
      }
    }
  }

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
        _sendFamilySms('血糖偏高', '${r.value1} mmol/L', r.recordTime.toIso8601String());
        break;
      }
      if (consecutiveLow >= consecutiveThreshold) {
        _showNotification(
          id: 4,
          title: '血糖偏低提醒',
          body: '最近$consecutiveLow次血糖均偏低，请注意补充糖分，如有不适请及时就医。',
        );
        _sendFamilySms('血糖偏低', '${r.value1} mmol/L', r.recordTime.toIso8601String());
        break;
      }
    }
  }

  Future<void> _sendFamilySms(String title, String value, String recordedAt) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString('profile_name') ?? '用户';
      final userId = prefs.getString('user_id') ?? 'default_user';
      await SmsAlertService().sendFamilyAlert(
        userId: userId,
        userName: name,
        alertTitle: title,
        value: value,
        recordedAt: recordedAt,
      );
    } catch (_) {}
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