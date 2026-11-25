import 'package:material_ui/material_ui.dart';

import 'core/api.dart';
import 'core/session.dart';
import 'pages/home_shell.dart';
import 'pages/login_page.dart';

void main() {
  runApp(const DispatchApp());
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
