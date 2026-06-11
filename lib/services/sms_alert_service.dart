import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';

class SmsAlertService {
  static final SmsAlertService _instance = SmsAlertService._internal();
  factory SmsAlertService() => _instance;
  SmsAlertService._internal();

  /// 向所有绑定家属发送短信告警
  /// 失败时静默降级，不影响 App 正常运行
  Future<void> sendFamilyAlert({
    required String userId,
    required String userName,
    required String alertTitle,
    required String value,
    required String recordedAt,
  }) async {
    try {
      final url = Uri.parse(ApiConfig.url(ApiConfig.alertSmsPath));
      final body = jsonEncode({
        'user_id': userId,
        'user_name': userName,
        'alert_type': 'bp_high',
        'alert_title': alertTitle,
        'value': value,
        'recorded_at': recordedAt,
      });

      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: body,
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        debugPrint('📱 SmsAlertService: ${data['message']}');
      } else {
        debugPrint('⚠️ SmsAlertService: 后端返回 ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('⚠️ SmsAlertService: 发送失败（后端可能未启动）— $e');
    }
  }
}