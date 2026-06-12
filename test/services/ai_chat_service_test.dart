import 'package:flutter_test/flutter_test.dart';
import 'package:elderly_health_manager/services/ai_chat_service.dart';
import 'package:elderly_health_manager/models/chat_message.dart';

void main() {
  group('AiChatService', () {
    late AiChatService service;

    setUp(() {
      service = AiChatService();
    });

    group('buildSystemPrompt', () {
      test('includes age and gender when profile has data', () {
        final prompt = service.buildSystemPrompt(
          age: 70,
          gender: '男',
          diseases: ['高血压'],
          height: 170,
          dietPreference: '低盐',
          recentRecordsSummary: '近7天血压记录3次，平均145/90',
        );

        expect(prompt, contains('70岁'));
        expect(prompt, contains('男性'));
        expect(prompt, contains('高血压'));
        expect(prompt, contains('低盐'));
        expect(prompt, contains('近7天血压记录3次'));
      });

      test('works with minimal profile', () {
        final prompt = service.buildSystemPrompt(
          age: 0,
          gender: '',
          diseases: const [],
          height: null,
          dietPreference: null,
          recentRecordsSummary: '',
        );

        expect(prompt, contains('老年健康顾问'));
        expect(prompt.length, greaterThan(20));
      });

      test('handles empty diseases list', () {
        final prompt = service.buildSystemPrompt(
          age: 65,
          gender: '女',
          diseases: const [],
          height: null,
          dietPreference: null,
          recentRecordsSummary: '',
        );

        expect(prompt, contains('65岁'));
        expect(prompt, contains('女性'));
      });
    });

    group('buildMessagesBody', () {
      test('wraps system prompt and history in API format', () {
        final messages = service.buildMessagesBody(
          systemPrompt: '你是健康助手',
          history: [
            ChatMessage(
              id: '1', content: '你好', role: ChatRole.user,
              timestamp: DateTime.now(), isVoiceInput: false,
            ),
            ChatMessage(
              id: '2', content: '您好', role: ChatRole.assistant,
              timestamp: DateTime.now(), isVoiceInput: false,
            ),
          ],
          newMessage: '我头疼',
        );

        expect(messages.length, 4);
        expect(messages[0]['role'], 'system');
        expect(messages[0]['content'], '你是健康助手');
        expect(messages[1]['role'], 'user');
        expect(messages[1]['content'], '你好');
        expect(messages[2]['role'], 'assistant');
        expect(messages[2]['content'], '您好');
        expect(messages[3]['role'], 'user');
        expect(messages[3]['content'], '我头疼');
      });

      test('limits history to last N messages', () {
        final history = List.generate(30, (i) => ChatMessage(
          id: '$i', content: 'msg$i', role: ChatRole.user,
          timestamp: DateTime.now(), isVoiceInput: false,
        ));

        final messages = service.buildMessagesBody(
          systemPrompt: '你是助手',
          history: history,
          newMessage: '最新问题',
        );

        // system + up to 20 history + 1 new user = max 22
        expect(messages.length, lessThanOrEqualTo(22));
      });
    });
  });
}