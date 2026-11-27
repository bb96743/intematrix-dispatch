import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'core/api.dart';
import 'core/session.dart';
import 'pages/home_shell.dart';
import 'pages/login_page.dart';

void main() {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      _installErrorHandlers();
      // 先恢复本地登录态，避免冷启动闪一下登录页
      try {
        await Session.restore();
      } catch (e) {
        debugPrint('恢复登录态失败：$e');
      }
      runApp(const DispatchApp());
    },
    (error, stack) {
      // 兜底：未捕获的异步异常不再让进程静默退出
      debugPrint('未捕获异常：$error\n$stack');
    },
  );
}

/// release 包里任何渲染异常都只会显示一块灰色，用户完全不知道发生了什么。
/// 这里换成一张可读的提示卡，详情只在 debug 下展示。
void _installErrorHandlers() {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('Flutter 异常：${details.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('平台异常：$error\n$stack');
    return true;
  };
  ErrorWidget.builder = (details) => Directionality(
    textDirection: TextDirection.ltr,
    child: ColoredBox(
      color: const Color(0xFFF4F6F9),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 40, color: Color(0xFFB26A00)),
              const SizedBox(height: 12),
              const Text(
                '这个页面出了点问题',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF23303F)),
              ),
              const SizedBox(height: 6),
              const Text(
                '返回上一级重新进入即可，若持续出现请截图反馈给客服。',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, height: 1.5, color: Color(0xFF5B6779)),
              ),
              if (kDebugMode) ...[
                const SizedBox(height: 10),
                Text(
                  details.exceptionAsString(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF9AA4B5)),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

class DispatchApp extends StatelessWidget {
  const DispatchApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF1677FF),
      brightness: Brightness.light,
    );
    return ValueListenableBuilder<bool>(
      valueListenable: Session.loggedIn,
      builder: (context, logged, _) {
        return MaterialApp(
          title: '上门维修 · 师傅端',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: scheme,
            scaffoldBackgroundColor: const Color(0xFFF4F6F9),
            appBarTheme: AppBarTheme(
              backgroundColor: const Color(0xFFF4F6F9),
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              centerTitle: false,
              titleTextStyle: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
            cardTheme: CardThemeData(
              elevation: 0,
              color: Colors.white,
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Color(0xFFEDEFF3)),
              ),
            ),
            inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: const Color(0xFFF7F8FA),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: scheme.primary, width: 1.4),
              ),
            ),
            snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
          ),
          home: logged ? const HomeShell() : const LoginPage(),
        );
      },
    );
  }
}

/// 统一轻提示
void toast(BuildContext context, String text, {bool error = false}) {
  final scheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: error ? scheme.error : const Color(0xFF23303F),
      duration: const Duration(seconds: 3),
    ));
}

/// 后端报错时如果是登录过期，顺手把本地登录态清掉。
/// 注意必须是泛型：声明成 `Future<void>` 会让 `await guard(...)` 永远拿到 void。
Future<T> guard<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on ApiException catch (e) {
    if (e.isUnauthorized) {
      await Session.logout();
    }
    rethrow;
  }
}
