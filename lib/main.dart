import 'package:flutter/material.dart';
import 'dart:async';
import 'pages/home_page.dart';
import 'pages/login_page.dart';
import 'services/alert_service.dart';
import 'services/auth_service.dart';
import 'services/device_sync_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AlertService().initialize();
  await DeviceSyncService().initialize();

  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.dumpErrorToConsole(details);
    debugPrint('🚨 [FlutterError] ${details.exception}');
  };
  runZonedGuarded(
    () {
      runApp(ElderlyHealthApp(key: appKey));
    },
    (error, stackTrace) {
      debugPrint('🚨 [runZonedGuarded] 未捕获的异常: $error');
      debugPrint('📜 堆栈跟踪: $stackTrace');
    },
  );
}

final GlobalKey<_ElderlyHealthAppState> appKey = GlobalKey<_ElderlyHealthAppState>();

class ElderlyHealthApp extends StatefulWidget {
  const ElderlyHealthApp({super.key});



  @override
  State<ElderlyHealthApp> createState() => _ElderlyHealthAppState();
}

class _ElderlyHealthAppState extends State<ElderlyHealthApp> {
  bool _showHome = false;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _tryRestoreSession();
  }

  Future<void> _tryRestoreSession() async {
    final restored = await AuthService().restoreSession();
    if (mounted) {
      setState(() {
        _showHome = restored;
        _checking = false;
      });
    }
  }

  void _onLoginSuccess() {
    setState(() => _showHome = true);
  }

  void onLogout() {
    setState(() => _showHome = false);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '老年人健康管理',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,

        textTheme: const TextTheme(
          displayLarge: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
          displayMedium: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
          displaySmall: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
          titleMedium: TextStyle(fontSize: 20, fontWeight: FontWeight.w500),
          bodyLarge: TextStyle(fontSize: 18),
          bodyMedium: TextStyle(fontSize: 16),
        ),

        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(120, 50),
            textStyle: const TextStyle(fontSize: 20),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          ),
        ),

        appBarTheme: const AppBarTheme(
          centerTitle: true,
          titleTextStyle: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      home: _checking
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : _showHome
              ? const HomePage()
              : LoginPage(onLoginSuccess: _onLoginSuccess),
    );
  }
}