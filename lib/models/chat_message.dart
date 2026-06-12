/// AI 对话消息模型
///
/// 表示 AI 聊天中的一条消息，支持 JSON 序列化以便 SharedPreferences 持久化存储。
/// [ChatRole.user] 表示用户发送的消息，[ChatRole.assistant] 表示 AI 回复。
enum ChatRole { user, assistant }

class ChatMessage {
  final String id;
  final String content;
  final ChatRole role;
  final DateTime timestamp;
  final bool isVoiceInput;

  ChatMessage({
    required this.id,
    required this.content,
    required this.role,
    required this.timestamp,
    this.isVoiceInput = false,
  });

  bool get isUser => role == ChatRole.user;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'content': content,
      'role': role.name,
      'timestamp': timestamp.toIso8601String(),
      'isVoiceInput': isVoiceInput,
    };
  }

  factory ChatMessage.fromMap(Map<String, dynamic> map) {
    return ChatMessage(
      id: map['id'] as String,
      content: map['content'] as String,
      role: map['role'] == 'assistant' ? ChatRole.assistant : ChatRole.user,
      timestamp: DateTime.parse(map['timestamp'] as String),
      isVoiceInput: map['isVoiceInput'] as bool? ?? false,
    );
  }
}