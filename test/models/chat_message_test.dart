import 'package:flutter_test/flutter_test.dart';
import 'package:elderly_health_manager/models/chat_message.dart';

void main() {
  group('ChatMessage', () {
    test('constructor sets all fields', () {
      final now = DateTime.now();
      final msg = ChatMessage(
        id: 'msg-001',
        content: '我的血压正常吗？',
        role: ChatRole.user,
        timestamp: now,
        isVoiceInput: true,
      );

      expect(msg.id, 'msg-001');
      expect(msg.content, '我的血压正常吗？');
      expect(msg.role, ChatRole.user);
      expect(msg.timestamp, now);
      expect(msg.isVoiceInput, true);
    });

    test('isUser returns true for user role', () {
      final msg = ChatMessage(
        id: '1',
        content: 'hello',
        role: ChatRole.user,
        timestamp: DateTime.now(),
        isVoiceInput: false,
      );
      expect(msg.isUser, true);
    });

    test('isUser returns false for assistant role', () {
      final msg = ChatMessage(
        id: '1',
        content: 'hello',
        role: ChatRole.assistant,
        timestamp: DateTime.now(),
        isVoiceInput: false,
      );
      expect(msg.isUser, false);
    });

    test('toMap produces correct JSON map', () {
      final now = DateTime(2026, 6, 12, 10, 30);
      final msg = ChatMessage(
        id: 'msg-001',
        content: '测试消息',
        role: ChatRole.user,
        timestamp: now,
        isVoiceInput: true,
      );

      final map = msg.toMap();
      expect(map['id'], 'msg-001');
      expect(map['content'], '测试消息');
      expect(map['role'], 'user');
      expect(map['isVoiceInput'], true);
      expect(map['timestamp'], '2026-06-12T10:30:00.000');
    });

    test('fromMap parses correctly', () {
      final map = {
        'id': 'msg-002',
        'content': 'AI回复',
        'role': 'assistant',
        'timestamp': '2026-06-12T14:00:00.000',
        'isVoiceInput': false,
      };

      final msg = ChatMessage.fromMap(map);
      expect(msg.id, 'msg-002');
      expect(msg.content, 'AI回复');
      expect(msg.role, ChatRole.assistant);
      expect(msg.isVoiceInput, false);
      expect(msg.timestamp, DateTime(2026, 6, 12, 14, 0, 0));
    });

    test('toMap and fromMap round-trip', () {
      final now = DateTime.now();
      final original = ChatMessage(
        id: 'round-trip-test',
        content: '往返测试',
        role: ChatRole.assistant,
        timestamp: now,
        isVoiceInput: false,
      );

      final restored = ChatMessage.fromMap(original.toMap());
      expect(restored.id, original.id);
      expect(restored.content, original.content);
      expect(restored.role, original.role);
      expect(restored.isVoiceInput, original.isVoiceInput);
    });

    test('default isVoiceInput is false', () {
      final msg = ChatMessage(
        id: '1',
        content: 'text',
        role: ChatRole.user,
        timestamp: DateTime.now(),
      );

      expect(msg.isVoiceInput, false);
    });
  });

  group('ChatRole', () {
    test('ChatRole.user name is "user"', () {
      expect(ChatRole.user.name, 'user');
    });

    test('ChatRole.assistant name is "assistant"', () {
      expect(ChatRole.assistant.name, 'assistant');
    });
  });
}