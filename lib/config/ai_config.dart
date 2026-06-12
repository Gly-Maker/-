/// DeepSeek API 配置
///
/// 使用方式：将 apiKey 替换为你的 DeepSeek API Key
/// 获取地址：https://platform.deepseek.com/api_keys
class AiConfig {
  AiConfig._();

  /// TODO: 替换为你的 DeepSeek API Key
  static const String apiKey = 'YOUR_DEEPSEEK_API_KEY';
  static const String baseUrl = 'https://api.deepseek.com/v1';
  static const String chatEndpoint = '/chat/completions';
  static const String model = 'deepseek-chat';

  /// 完整的聊天 API URL
  static String get chatUrl => '$baseUrl$chatEndpoint';

  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 15);

  /// 每次请求携带的最大历史消息数
  static const int maxHistoryMessages = 20;
}