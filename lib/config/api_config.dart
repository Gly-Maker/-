/// API 配置 — 与 Python FastAPI 后端对接
class ApiConfig {
  ApiConfig._();

  /// 后端基础地址
  /// Android 模拟器用 10.0.2.2 访问宿主机 localhost
  /// 真机调试替换为电脑局域网 IP
  static const String baseUrl = 'http://192.168.0.106:8000';

  /// API 版本前缀
  static const String apiPrefix = '/api/v1';

  /// 完整 API 地址
  static String get apiBaseUrl => '$baseUrl$apiPrefix';

  // ── 认证 ──
  static const String loginPath = '/auth/login';
  static const String registerPath = '/auth/register';

  // ── 健康记录 ──
  static const String recordsPath = '/records';

  // ── 数据同步 ──
  static const String syncUploadPath = '/sync/upload';
  static const String syncDownloadPath = '/sync/download';

  // ── 家属绑定 ──
  static const String familyListPath = '/family/list';
  static const String familyBindPath = '/family/bind';
  static const String familyUnbindPath = '/family/unbind';

  // ── 告警推送 ──
  static const String alertSendPath = '/alert/send';

  // ── HTTP 配置 ──
  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 15);

  /// 获取完整 URL
  static String url(String path) => '$apiBaseUrl$path';
}