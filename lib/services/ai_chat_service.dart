/// AI 对话服务 — 封装 DeepSeek API 调用
///
/// 负责构建 System Prompt（注入用户健康档案和近期数据摘要）、
/// 格式化 API 请求、发送 HTTP 请求并解析响应。
/// DeepSeek API 兼容 OpenAI 格式。
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/ai_config.dart';
import '../models/chat_message.dart';

class AiChatService {
  /// 构建 System Prompt，注入用户健康档案和数据摘要
  String buildSystemPrompt({
    required int age,
    required String gender,
    required List<String> diseases,
    required double? height,
    required String? dietPreference,
    required String recentRecordsSummary,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('你是一位专业的老年健康顾问，名为"健康小助手"。');
    buffer.writeln('回答要求：简短易懂（150字以内）、语气温暖亲切、使用大白话、适合老年人阅读理解。');
    buffer.writeln('如果用户问非健康类问题，友好地简短回答。');

    if (age > 0) {
      final normalizedGender = gender == '男' ? '男性' : (gender == '女' ? '女性' : gender);
      buffer.write('用户：${age}岁$normalizedGender');
      if (height != null && height > 0) {
        buffer.write('，身高${height.toStringAsFixed(0)}cm');
      }
      if (diseases.isNotEmpty) {
        buffer.write('，患有${diseases.join('、')}');
      }
      if (dietPreference != null && dietPreference.isNotEmpty) {
        buffer.write('，饮食偏好：$dietPreference');
      }
      buffer.writeln('。');
    }

    if (recentRecordsSummary.isNotEmpty) {
      buffer.writeln(recentRecordsSummary);
    }

    return buffer.toString();
  }

  /// 构建 API 请求的 messages 数组
  List<Map<String, String>> buildMessagesBody({
    required String systemPrompt,
    required List<ChatMessage> history,
    required String newMessage,
  }) {
    final messages = <Map<String, String>>[];

    messages.add({'role': 'system', 'content': systemPrompt});

    final recentHistory = history.reversed.take(AiConfig.maxHistoryMessages).toList().reversed;
    for (final msg in recentHistory) {
      messages.add({
        'role': msg.isUser ? 'user' : 'assistant',
        'content': msg.content,
      });
    }

    messages.add({'role': 'user', 'content': newMessage});

    return messages;
  }

  /// 调用 DeepSeek API 获取回复
  Future<String?> sendMessage({
    required String systemPrompt,
    required List<ChatMessage> history,
    required String newMessage,
  }) async {
    debugPrint('🤖 [AiChatService] 发送消息到 DeepSeek');

    try {
      final messages = buildMessagesBody(
        systemPrompt: systemPrompt,
        history: history,
        newMessage: newMessage,
      );

      final body = jsonEncode({
        'model': AiConfig.model,
        'messages': messages,
        'stream': false,
      });

      debugPrint('    📤 请求体长度: ${body.length} 字符, ${messages.length} 条消息');

      final response = await http.post(
        Uri.parse(AiConfig.chatUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${AiConfig.apiKey}',
        },
        body: body,
      ).timeout(
        AiConfig.receiveTimeout,
        onTimeout: () {
          throw Exception('请求超时');
        },
      );

      debugPrint('    📥 响应状态: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final choices = data['choices'] as List;
        if (choices.isNotEmpty) {
          final content = choices[0]['message']['content'] as String;
          debugPrint('    ✅ AI回复长度: ${content.length}');
          return content.trim();
        }
        return null;
      } else {
        debugPrint('    ❌ API错误: ${response.statusCode} ${response.body}');
        String errorMsg;
        try {
          final errorData = jsonDecode(response.body);
          errorMsg = errorData['error']?['message'] ?? 'AI服务异常';
        } catch (_) {
          errorMsg = 'AI服务异常 (HTTP ${response.statusCode})';
        }
        throw Exception(errorMsg);
      }
    } catch (e) {
      debugPrint('❌ [AiChatService] 发送失败: $e');
      rethrow;
    }
  }
}