import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/health_record.dart';

/// 健壮的本地数据存储服务
class StorageService {
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  static const String _recordsKey = 'health_records';

  /// 保存健康记录 (核心修复方法)
  Future<bool> saveRecord(HealthRecord record) async {
    debugPrint('💾 [saveRecord] 开始保存记录，ID: ${record.id}');
    try {
      final prefs = await SharedPreferences.getInstance();
      debugPrint('    ✅ SharedPreferences 实例获取成功');

      // 1. 获取现有记录
      final List<HealthRecord> existingRecords = await _getAllRecordsInternal(prefs);
      debugPrint('    📄 现有记录数: ${existingRecords.length}');

      // 2. 创建新记录列表 (避免直接修改原列表)
      final List<HealthRecord> newRecords = List.from(existingRecords);
      newRecords.insert(0, record); // 最新记录在前
      debugPrint('    🔢 新记录列表长度: ${newRecords.length}');

      // 3. 转换为JSON字符串列表
      final List<String> jsonList = [];
      for (int i = 0; i < newRecords.length; i++) {
        try {
          final r = newRecords[i];
          final jsonMap = {
            'id': r.id,
            'type': r.type,
            'value1': r.value1,
            'value2': r.value2,
            'unit': r.unit,
            'recordTime': r.recordTime.toIso8601String(),
            'note': r.note,
          };
          final jsonString = jsonEncode(jsonMap);
          jsonList.add(jsonString);
          debugPrint('      ✅ 记录[$i] JSON化成功，长度: ${jsonString.length}');
        } catch (e) {
          debugPrint('      ❌ 记录[$i] JSON化失败，跳过。错误: $e');
          // 跳过无法序列化的记录，避免污染整个列表
        }
      }
      debugPrint('    📊 有效JSON记录数: ${jsonList.length}');

      if (jsonList.isEmpty) {
        debugPrint('    ⚠️  无有效JSON记录可保存');
        return false;
      }

      // 4. 保存到 SharedPreferences
      final bool saveResult = await prefs.setStringList(_recordsKey, jsonList);
      debugPrint('    💿 写入SharedPreferences结果: $saveResult');

      // 5. 立即验证保存结果
      if (saveResult) {
        final List<String>? savedList = prefs.getStringList(_recordsKey);
        final int savedCount = savedList?.length ?? 0;
        debugPrint('    🔍 立即验证: 存储中现有 $savedCount 条记录');
        if (savedCount != jsonList.length) {
          debugPrint('    ⚠️  警告: 保存数量(${jsonList.length})与验证数量($savedCount)不符');
        }
      }

      return saveResult;
    } catch (e, stackTrace) {
      debugPrint('❌ [saveRecord] 保存过程发生未预期异常: $e');
      debugPrint('📜 堆栈: $stackTrace');
      return false;
    }
  }

  /// 获取所有记录
  Future<List<HealthRecord>> getAllRecords() async {
    debugPrint('📂 [getAllRecords] 开始获取所有记录');
    try {
      final prefs = await SharedPreferences.getInstance();
      return await _getAllRecordsInternal(prefs);
    } catch (e) {
      debugPrint('❌ [getAllRecords] 获取失败: $e');
      return [];
    }
  }

  /// 内部获取记录方法
  Future<List<HealthRecord>> _getAllRecordsInternal(SharedPreferences prefs) async {
    final List<HealthRecord> records = [];
    try {
      final List<String>? jsonStringList = prefs.getStringList(_recordsKey);
      debugPrint('    🔑 从键“$_recordsKey”读取，原始数据: $jsonStringList');

      if (jsonStringList == null || jsonStringList.isEmpty) {
        debugPrint('    📭 存储为空或键不存在');
        return records;
      }

      debugPrint('    📄 找到 ${jsonStringList.length} 条原始JSON记录');
      for (int i = 0; i < jsonStringList.length; i++) {
        try {
          final jsonString = jsonStringList[i];
          final Map<String, dynamic> jsonMap = jsonDecode(jsonString);
          final record = HealthRecord(
            id: jsonMap['id'],
            type: jsonMap['type'] as String,
            value1: (jsonMap['value1'] as num).toDouble(),
            value2: jsonMap['value2'] != null ? (jsonMap['value2'] as num).toDouble() : null,
            unit: jsonMap['unit'] as String,
            recordTime: DateTime.parse(jsonMap['recordTime'] as String),
            note: jsonMap['note'] as String?,
          );
          records.add(record);
          debugPrint('      ✅ 成功解析记录[$i]: ${record.type} ${record.value1}');
        } catch (e) {
          debugPrint('      ❌ 解析记录[$i]失败，跳过。JSON: ${jsonStringList[i]}');
          debugPrint('         错误: $e');
        }
      }
      debugPrint('    ✅ 最终解析成功 ${records.length} 条记录');
    } catch (e, stackTrace) {
      debugPrint('❌ [_getAllRecordsInternal] 内部解析异常: $e');
      debugPrint('📜 堆栈: $stackTrace');
    }
    return records;
  }

  /// 按类型获取记录
  Future<List<HealthRecord>> getRecordsByType(String type) async {
    final all = await getAllRecords();
    return all.where((record) => record.type == type).toList();
  }

  /// 获取最近N条记录
  Future<List<HealthRecord>> getRecentRecords(int count) async {
    final all = await getAllRecords();
    all.sort((a, b) => b.recordTime.compareTo(a.recordTime));
    return all.take(count).toList();
  }

  /// 获取指定日期范围内的记录
  Future<List<HealthRecord>> getRecordsInRange({
    required DateTime start,
    required DateTime end,
  }) async {
    final all = await getAllRecords();
    return all.where((r) =>
        r.recordTime.isAfter(start.subtract(const Duration(seconds: 1))) &&
        r.recordTime.isBefore(end.add(const Duration(days: 1))),
    ).toList();
  }

  /// 根据ID删除记录
  Future<bool> deleteRecord(int recordId) async {
    debugPrint('🗑️  [deleteRecord] 尝试删除ID: $recordId');
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<HealthRecord> allRecords = await _getAllRecordsInternal(prefs);

      final List<HealthRecord> remaining = allRecords.where((r) => r.id != recordId).toList();

      if (remaining.length == allRecords.length) {
        debugPrint('    ⚠️  未找到ID为 $recordId 的记录');
        return false;
      }

      // 保存剩余记录
      final List<String> jsonList = remaining.map((r) {
        return jsonEncode({
          'id': r.id,
          'type': r.type,
          'value1': r.value1,
          'value2': r.value2,
          'unit': r.unit,
          'recordTime': r.recordTime.toIso8601String(),
          'note': r.note,
        });
      }).toList();

      final result = await prefs.setStringList(_recordsKey, jsonList);
      debugPrint('    💿 删除后保存结果: $result');
      return result;
    } catch (e) {
      debugPrint('❌ [deleteRecord] 删除失败: $e');
      return false;
    }
  }

  /// 清空所有记录
  Future<bool> clearAllRecords() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.remove(_recordsKey);
    } catch (e) {
      debugPrint('❌ [clearAllRecords] 清空失败: $e');
      return false;
    }
  }

  /// 打印调试信息
  Future<void> debugPrintStorage() async {
    debugPrint('=== StorageService 调试信息 ===');
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys();
    debugPrint('所有存储键: $keys');
    for (final key in keys) {
      final value = prefs.get(key);
      debugPrint('  $key: $value');
    }
    debugPrint('=============================');
  }
}
