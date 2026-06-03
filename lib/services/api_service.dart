import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';

typedef HeadersProvider = Future<Map<String, String>> Function();

class ApiException implements Exception {
  final int? statusCode;
  final String message;
  const ApiException(this.message, [this.statusCode]);

  @override
  String toString() => 'ApiException($statusCode): $message';
}

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  final http.Client _client = http.Client();
  HeadersProvider? _headersProvider;

  /// 设置认证头提供者（由 AuthService 注入）
  void setHeadersProvider(HeadersProvider provider) {
    _headersProvider = provider;
  }

  Future<Map<String, String>> _baseHeaders() async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (_headersProvider != null) {
      final authHeaders = await _headersProvider!();
      headers.addAll(authHeaders);
    }
    return headers;
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    return Uri.parse(ApiConfig.url(path)).replace(queryParameters: query);
  }

  // ── GET ──

  Future<Map<String, dynamic>> get(String path, {
    Map<String, String>? query,
  }) async {
    final uri = _uri(path, query);
    debugPrint('🌐 GET $uri');
    try {
      final response = await _client
          .get(uri, headers: await _baseHeaders())
          .timeout(ApiConfig.receiveTimeout);
      return _handleResponse(response);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('网络请求失败: $e');
    }
  }

  /// GET 返回原始列表
  Future<List<dynamic>> getList(String path, {
    Map<String, String>? query,
  }) async {
    final uri = _uri(path, query);
    debugPrint('🌐 GET (list) $uri');
    try {
      final response = await _client
          .get(uri, headers: await _baseHeaders())
          .timeout(ApiConfig.receiveTimeout);
      return _handleListResponse(response);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('网络请求失败: $e');
    }
  }

  // ── POST ──

  Future<Map<String, dynamic>> post(String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = _uri(path);
    debugPrint('🌐 POST $uri');
    debugPrint('   body: $body');
    try {
      final response = await _client
          .post(uri, headers: await _baseHeaders(), body: jsonEncode(body))
          .timeout(ApiConfig.receiveTimeout);
      return _handleResponse(response);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('网络请求失败: $e');
    }
  }

  /// POST 返回列表
  Future<List<dynamic>> postForList(String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = _uri(path);
    debugPrint('🌐 POST (list) $uri');
    try {
      final response = await _client
          .post(uri, headers: await _baseHeaders(), body: jsonEncode(body))
          .timeout(ApiConfig.receiveTimeout);
      return _handleListResponse(response);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('网络请求失败: $e');
    }
  }

  // ── PUT ──

  Future<Map<String, dynamic>> put(String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = _uri(path);
    debugPrint('🌐 PUT $uri');
    try {
      final response = await _client
          .put(uri, headers: await _baseHeaders(), body: jsonEncode(body))
          .timeout(ApiConfig.receiveTimeout);
      return _handleResponse(response);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('网络请求失败: $e');
    }
  }

  // ── DELETE ──

  Future<Map<String, dynamic>> delete(String path) async {
    final uri = _uri(path);
    debugPrint('🌐 DELETE $uri');
    try {
      final response = await _client
          .delete(uri, headers: await _baseHeaders())
          .timeout(ApiConfig.receiveTimeout);
      return _handleResponse(response);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('网络请求失败: $e');
    }
  }

  // ── Response handlers ──

  Map<String, dynamic> _handleResponse(http.Response response) {
    debugPrint('   ← ${response.statusCode}');
    _logBody(response.body);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body);
      // FastAPI convention: { "code": 0, "message": "...", "data": {...} }
      if (decoded is Map<String, dynamic>) {
        if (decoded.containsKey('data') && decoded['data'] != null) {
          return decoded['data'] is Map<String, dynamic>
              ? decoded['data'] as Map<String, dynamic>
              : {'list': decoded['data']};
        }
        return decoded;
      }
      return {'raw': decoded};
    }

    if (response.statusCode == 401) {
      throw ApiException('登录已过期，请重新登录', 401);
    }

    String message;
    try {
      final decoded = jsonDecode(response.body);
      message = decoded['message'] ?? decoded['detail'] ?? '请求失败';
    } catch (_) {
      message = '服务器错误 (${response.statusCode})';
    }
    throw ApiException(message, response.statusCode);
  }

  List<dynamic> _handleListResponse(http.Response response) {
    debugPrint('   ← ${response.statusCode}');
    _logBody(response.body);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> && decoded.containsKey('data')) {
        return decoded['data'] is List ? decoded['data'] as List : [decoded['data']];
      }
      if (decoded is List) return decoded;
      return [decoded];
    }

    final message = _extractErrorMessage(response);
    throw ApiException(message, response.statusCode);
  }

  String _extractErrorMessage(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      return decoded['message'] ?? decoded['detail'] ?? '请求失败';
    } catch (_) {
      return '服务器错误 (${response.statusCode})';
    }
  }

  void _logBody(String body) {
    if (body.length <= 500) {
      debugPrint('   body: $body');
    } else {
      debugPrint('   body: ${body.substring(0, 200)}... (${body.length} chars)');
    }
  }

  void dispose() {
    _client.close();
  }
}