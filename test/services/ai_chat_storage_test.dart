import 'package:flutter_test/flutter_test.dart';
import 'package:elderly_health_manager/models/chat_message.dart';
import 'package:elderly_health_manager/services/ai_chat_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('AiChatStorage', () {
    late AiChatStorage storage;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      storage = AiChatStorage();
    });

    ChatMessage _makeMsg(String id, String content, ChatRole role) {
      return ChatMessage(
        id: id,
        content: content,
        role: role,
        timestamp: DateTime(2026, 6, 12, 10, 0).add(Duration(minutes: int.tryParse(id.split('-').last) ?? 0)),
        isVoiceInput: false,
      );
    }

    test('saveMessage stores a message', () async {
      final msg = _makeMsg('msg-1', '你好', ChatRole.user);
      final result = await storage.saveMessage(msg);
      expect(result, true);
    });

    test('getMessages returns saved messages', () async {
      await storage.saveMessage(_makeMsg('msg-1', '你好', ChatRole.user));
      await storage.saveMessage(_makeMsg('msg-2', '您好！有什么可以帮您？', ChatRole.assistant));

      final messages = await storage.getMessages();
      expect(messages.length, 2);
      expect(messages[0].content, '您好！有什么可以帮您？');
      expect(messages[1].content, '你好');
    });

    test('getRecentMessages limits results', () async {
      for (int i = 1; i <= 15; i++) {
        await storage.saveMessage(_makeMsg('msg-$i', '消息$i', ChatRole.user));
      }

      final recent = await storage.getRecentMessages(10);
      expect(recent.length, 10);
    });

    test('clearHistory removes all messages', () async {
      await storage.saveMessage(_makeMsg('msg-1', '你好', ChatRole.user));
      await storage.clearHistory();

      final messages = await storage.getMessages();
      expect(messages, isEmpty);
    });

    test('count returns message count', () async {
      await storage.saveMessage(_makeMsg('msg-1', '你好', ChatRole.user));
      await storage.saveMessage(_makeMsg('msg-2', '回复', ChatRole.assistant));

      final count = await storage.count();
      expect(count, 2);
    });
  });
}