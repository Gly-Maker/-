/// AI 聊天记录本地持久化服务
///
/// 将聊天消息以 JSON 格式存储在 SharedPreferences 中，遵循与 StorageService 相同的模式。
/// 消息按最新优先排序（index 0 为最新），支持增删查操作。
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/chat_message.dart';

class AiChatStorage {
  static const String _chatKey = 'ai_chat_history';

  Future<bool> saveMessage(ChatMessage message) async {
    debugPrint('💬 [AiChatStorage] 保存消息: ${message.id}');
    try {
      final prefs = await SharedPreferences.getInstance();
      final messages = await _getAllMessages(prefs);
      messages.insert(0, message);

      final jsonList = messages.map((m) => jsonEncode(m.toMap())).toList();
      final result = await prefs.setStringList(_chatKey, jsonList);
      debugPrint('    💿 保存结果: $result, 总消息数: ${jsonList.length}');
      return result;
    } catch (e) {
      debugPrint('❌ [AiChatStorage] 保存失败: $e');
      return false;
    }
  }

  Future<List<ChatMessage>> getMessages() async {
    final prefs = await SharedPreferences.getInstance();
    return _getAllMessages(prefs);
  }

  Future<List<ChatMessage>> getRecentMessages(int count) async {
    final prefs = await SharedPreferences.getInstance();
    final List<String>? jsonList = prefs.getStringList(_chatKey);
    if (jsonList == null || jsonList.isEmpty) return [];

    final messages = <ChatMessage>[];
    final limit = count < jsonList.length ? count : jsonList.length;
    for (int i = 0; i < limit; i++) {
      try {
        final map = jsonDecode(jsonList[i]) as Map<String, dynamic>;
        messages.add(ChatMessage.fromMap(map));
      } catch (e) {
        debugPrint('⚠️ [AiChatStorage] 解析消息失败，跳过: $e');
      }
    }
    return messages;
  }

  Future<int> count() async {
    final prefs = await SharedPreferences.getInstance();
    final List<String>? jsonList = prefs.getStringList(_chatKey);
    return jsonList?.length ?? 0;
  }

  Future<bool> clearHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final result = await prefs.remove(_chatKey);
      debugPrint('🗑️ [AiChatStorage] 清空聊天记录');
      return result;
    } catch (e) {
      debugPrint('❌ [AiChatStorage] 清空失败: $e');
      return false;
    }
  }

  Future<List<ChatMessage>> _getAllMessages(SharedPreferences prefs) async {
    final List<ChatMessage> messages = [];
    try {
      final List<String>? jsonList = prefs.getStringList(_chatKey);
      if (jsonList == null || jsonList.isEmpty) return messages;

      for (final jsonStr in jsonList) {
        try {
          final map = jsonDecode(jsonStr) as Map<String, dynamic>;
          messages.add(ChatMessage.fromMap(map));
        } catch (e) {
          debugPrint('⚠️ [AiChatStorage] 解析消息失败，跳过: $e');
        }
      }
    } catch (e) {
      debugPrint('❌ [AiChatStorage] 读取失败: $e');
    }
    return messages;
  }
}