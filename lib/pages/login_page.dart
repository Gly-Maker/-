import 'package:flutter/material.dart';
import '../services/auth_service.dart';

class LoginPage extends StatefulWidget {
  /// 登录成功回调
  final VoidCallback? onLoginSuccess;

  const LoginPage({Key? key, this.onLoginSuccess}) : super(key: key);

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _isLogin = true;
  String? _errorMessage;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      debugPrint('⚠️ 表单验证未通过');
      return;
    }

    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    debugPrint('🔐 提交登录: $username (_isLogin=$_isLogin)');

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = _isLogin
          ? await AuthService().login(username, password)
          : await AuthService().register(username, password);

      debugPrint('🔐 登录结果: success=${result.success}, msg=${result.message}');

      if (!mounted) return;

      setState(() => _isLoading = false);

      if (result.success) {
        widget.onLoginSuccess?.call();
      } else {
        setState(() => _errorMessage = result.message);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.message, style: const TextStyle(fontSize: 18)), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      debugPrint('❌ 登录异常: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = '登录失败: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                const SizedBox(height: 60),
                // Logo / Title
                Icon(Icons.health_and_safety, size: 72, color: Colors.blue[300]),
                const SizedBox(height: 16),
                const Text(
                  '健康管家',
                  style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  '守护家人健康',
                  style: TextStyle(fontSize: 18, color: Colors.grey[500]),
                ),
                const SizedBox(height: 48),

                // Username
                TextFormField(
                  controller: _usernameController,
                  decoration: InputDecoration(
                    labelText: '用户名',
                    hintText: '请输入用户名',
                    prefixIcon: const Icon(Icons.person_outline),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  style: const TextStyle(fontSize: 18),
                  validator: (v) => (v == null || v.trim().isEmpty) ? '请输入用户名' : null,
                ),
                const SizedBox(height: 16),

                // Password
                TextFormField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: '密码',
                    hintText: '请输入密码',
                    prefixIcon: const Icon(Icons.lock_outline),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  style: const TextStyle(fontSize: 18),
                  validator: (v) {
                    if (v == null || v.isEmpty) return '请输入密码';
                    if (!_isLogin && v.length < 6) return '密码至少6位';
                    return null;
                  },
                ),
                const SizedBox(height: 24),

                // Error message
                if (_errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red[50],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: Colors.red),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(_errorMessage!, style: const TextStyle(fontSize: 16, color: Colors.red)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Submit button
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                      textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                          )
                        : Text(_isLogin ? '登录' : '注册'),
                  ),
                ),
                const SizedBox(height: 16),

                // Toggle login/register
                TextButton(
                  onPressed: () {
                    setState(() {
                      _isLogin = !_isLogin;
                      _errorMessage = null;
                    });
                  },
                  child: Text(
                    _isLogin ? '没有账号？点击注册' : '已有账号？点击登录',
                    style: const TextStyle(fontSize: 18),
                  ),
                ),

                const SizedBox(height: 32),

                // Skip login
                TextButton(
                  onPressed: () => widget.onLoginSuccess?.call(),
                  child: Text(
                    '跳过登录，离线使用',
                    style: TextStyle(fontSize: 16, color: Colors.grey[500]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}