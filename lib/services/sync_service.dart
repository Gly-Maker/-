import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/health_record.dart';
import '../config/api_config.dart';
import 'api_service.dart';
import 'auth_service.dart';
import 'storage_service.dart';

class SyncService {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();

  final ApiService _api = ApiService();
  final StorageService _storage = StorageService();
  final AuthService _auth = AuthService();

  static const _keyLastSync = 'last_sync_time';

  /// 获取上次同步时间
  Future<DateTime?> getLastSyncTime() async {
    final prefs = await SharedPreferences.getInstance();
    final ts = prefs.getString(_keyLastSync);
    if (ts == null) return null;
    return DateTime.tryParse(ts);
  }

  /// 完整双向同步
  Future<SyncResult> fullSync() async {
    if (!_auth.isLoggedIn) {
      return SyncResult(false, '未登录，无法同步');
    }

    debugPrint('🔄 开始双向同步...');
    int uploaded = 0;
    int downloaded = 0;

    try {
      uploaded = await _uploadLocal();
      downloaded = await _downloadRemote();
      await _updateSyncTime();

      debugPrint('✅ 同步完成：上传 $uploaded 条，下载 $downloaded 条');
      return SyncResult(true, '同步完成：上传$uploaded条，下载$downloaded条',
          uploaded: uploaded, downloaded: downloaded);
    } on ApiException catch (e) {
      debugPrint('❌ 同步失败: ${e.message}');
      return SyncResult(false, e.message);
    } catch (e) {
      debugPrint('❌ 同步异常: $e');
      return SyncResult(false, '同步失败，请检查网络后重试');
    }
  }

  /// 上传本地记录到服务器
  Future<int> _uploadLocal() async {
    final localRecords = await _storage.getAllRecords();
    if (localRecords.isEmpty) {
      debugPrint('   📭 无本地记录可上传');
      return 0;
    }

    final payload = localRecords.map((r) => r.toMap()).toList();
    debugPrint('   📤 上传 ${payload.length} 条本地记录...');

    try {
      final response = await _api.post(
        ApiConfig.syncUploadPath,
        body: {'records': payload},
      );
      final count = response['synced'] as int? ?? payload.length;
      debugPrint('   ✅ 上传成功: $count 条');
      return count;
    } on ApiException {
      rethrow;
    }
  }

  /// 从服务器下载记录并合并到本地
  Future<int> _downloadRemote() async {
    final lastSync = await getLastSyncTime();
    final query = <String, String>{};
    if (lastSync != null) {
      query['since'] = lastSync.toIso8601String();
    }

    debugPrint('   📥 下载远端记录 since=${lastSync?.toIso8601String() ?? "全部"}...');

    try {
      final list = await _api.getList(
        ApiConfig.syncDownloadPath,
        query: query.isNotEmpty ? query : null,
      );

      if (list.isEmpty) {
        debugPrint('   📭 无新记录');
        return 0;
      }

      debugPrint('   📥 收到 ${list.length} 条远端记录，合并中...');

      // 合并：以远端记录覆盖同 ID 的本地记录
      final localRecords = await _storage.getAllRecords();
      final localMap = <int, HealthRecord>{};
      for (final r in localRecords) {
        if (r.id != null) localMap[r.id!] = r;
      }

      int newCount = 0;
      for (final item in list) {
        try {
          final map = item is Map<String, dynamic>
              ? item
              : (item is String ? jsonDecode(item) : null);
          if (map == null) continue;

          final remoteRecord = HealthRecord.fromMap(_normalize(map));
          if (remoteRecord.id == null) continue;

          final existing = localMap[remoteRecord.id];
          if (existing == null || remoteRecord.recordTime.isAfter(existing.recordTime)) {
            await _storage.saveRecord(remoteRecord);
            newCount++;
          }
        } catch (e) {
          debugPrint('   ⚠️ 解析记录失败: $e');
        }
      }

      debugPrint('   ✅ 合并完成：新增/更新 $newCount 条');
      return newCount;
    } on ApiException {
      rethrow;
    }
  }

  /// 将 API 返回的字段名标准化为本地模型格式
  Map<String, dynamic> _normalize(Map<String, dynamic> map) {
    return {
      'id': map['id'],
      'type': map['type'],
      'value1': map['value1'],
      'value2': map['value2'],
      'unit': map['unit'],
      'recordTime': map['record_time'] ?? map['recordTime'],
      'note': map['note'],
    };
  }

  Future<void> _updateSyncTime() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLastSync, DateTime.now().toIso8601String());
  }
}

class SyncResult {
  final bool success;
  final String message;
  final int uploaded;
  final int downloaded;

  const SyncResult(this.success, this.message, {
    this.uploaded = 0,
    this.downloaded = 0,
  });
}