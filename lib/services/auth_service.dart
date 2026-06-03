import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';
import '../config/api_config.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal() {
    ApiService().setHeadersProvider(_authHeaders);
  }

  static const _keyToken = 'auth_token';
  static const _keyUserId = 'auth_user_id';
  static const _keyUsername = 'auth_username';
  static const _keyLocalUsers = 'local_users';

  String? _token;
  String? _userId;
  String? _username;

  bool get isLoggedIn => _token != null && _token!.isNotEmpty;
  String? get token => _token;
  String? get userId => _userId;
  String? get username => _username;

  /// 获取本地用户表
  Future<Map<String, String>> _loadLocalUsers() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyLocalUsers);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return {};
    }
  }

  /// 保存本地用户表
  Future<void> _saveLocalUsers(Map<String, String> users) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLocalUsers, jsonEncode(users));
  }

  /// 从 SharedPreferences 恢复登录态
  Future<bool> restoreSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _token = prefs.getString(_keyToken);
      _userId = prefs.getString(_keyUserId);
      _username = prefs.getString(_keyUsername);

      if (_token != null && _token!.isNotEmpty) {
        debugPrint('🔐 已恢复登录态: $_username');
        return true;
      }
    } catch (e) {
      debugPrint('❌ 恢复登录态失败: $e');
    }
    return false;
  }

  /// 登录（本地优先）
  Future<LoginResult> login(String username, String password) async {
    debugPrint('🔐 尝试登录: $username');

    // 1. 本地认证
    try {
      final localUsers = await _loadLocalUsers();
      if (localUsers.containsKey(username) && localUsers[username] == password) {
        await _setSession(username, 'local_${username.hashCode}');
        debugPrint('✅ 本地登录成功: $username');
        return LoginResult(true, '登录成功');
      }
      if (localUsers.containsKey(username)) {
        return LoginResult(false, '密码错误');
      }
      return LoginResult(false, '用户不存在，请先注册');
    } catch (e) {
      debugPrint('❌ 本地登录异常: $e');
      return LoginResult(false, '登录失败，请重试');
    }

    // 2. 远程 API（后端就绪后启用）
    // try {
    //   final response = await ApiService().post(
    //     ApiConfig.loginPath,
    //     body: {'username': username, 'password': password},
    //   );
    //   final token = response['access_token'] as String?;
    //   if (token != null) {
    //     await _setSession(username, token);
    //     return LoginResult(true, '登录成功');
    //   }
    // } on ApiException catch (e) {
    //   return LoginResult(false, e.message);
    // }
  }

  /// 注册（本地）
  Future<LoginResult> register(String username, String password) async {
    debugPrint('📝 注册新用户: $username');

    try {
      final localUsers = await _loadLocalUsers();
      if (localUsers.containsKey(username)) {
        return LoginResult(false, '该用户名已被注册');
      }

      localUsers[username] = password;
      await _saveLocalUsers(localUsers);

      debugPrint('✅ 注册成功，自动登录中...');
      return await login(username, password);
    } catch (e) {
      debugPrint('❌ 注册异常: $e');
      return LoginResult(false, '注册失败，请重试');
    }

    // 2. 远程 API（后端就绪后启用）
    // try {
    //   await ApiService().post(
    //     ApiConfig.registerPath,
    //     body: {'username': username, 'password': password},
    //   );
    //   return await login(username, password);
    // } on ApiException catch (e) {
    //   return LoginResult(false, e.message);
    // }
  }

  /// 设置登录会话
  Future<void> _setSession(String username, String token) async {
    _token = token;
    _userId = 'local_${username.hashCode}';
    _username = username;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyToken, _token!);
    await prefs.setString(_keyUserId, _userId!);
    await prefs.setString(_keyUsername, _username!);
  }

  /// 登出
  Future<void> logout() async {
    debugPrint('🔓 登出');
    _token = null;
    _userId = null;
    _username = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
    await prefs.remove(_keyUserId);
    await prefs.remove(_keyUsername);
  }

  /// 注入到 ApiService 的认证头
  Future<Map<String, String>> _authHeaders() async {
    final t = _token;
    return t != null ? {'Authorization': 'Bearer $t'} : {};
  }
}

class LoginResult {
  final bool success;
  final String message;
  const LoginResult(this.success, this.message);
}