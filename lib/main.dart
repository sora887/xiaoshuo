import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app_state.dart';
import 'pages/home_page.dart';

/// 最近的运行时错误，持久化到 SharedPreferences，可在「我的 → 诊断信息」查看。
Future<void> _saveDiag(String text) async {
  try {
    final p = await SharedPreferences.getInstance();
    final trimmed = text.length > 3000 ? '${text.substring(0, 3000)}…' : text;
    await p.setString(
        'lastDiag', '${DateTime.now().toString().substring(0, 19)}\n$trimmed');
  } catch (_) {
    // 诊断本身不允许再抛错。
  }
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // 框架错误：记录并在屏幕上显示可读报错（release 也不再是无声灰块）。
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    _saveDiag('${details.exception}\n${details.stack}');
  };
  // 未捕获的异步错误（网络、插件等）。
  PlatformDispatcher.instance.onError = (error, stack) {
    _saveDiag('$error\n$stack');
    return true;
  };
  // build/layout/paint 异常的默认渲染是 release 下的整块灰屏——换成可读报错。
  ErrorWidget.builder = (details) => _DiagErrorScreen(details: details);

  runApp(const XingqiongApp());
}

class _DiagErrorScreen extends StatelessWidget {
  final FlutterErrorDetails details;
  const _DiagErrorScreen({required this.details});

  @override
  Widget build(BuildContext context) {
    final text = '${details.exception}';
    return Material(
      color: const Color(0xFFFFF7F5),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('页面出错了',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFB4553F))),
              const SizedBox(height: 6),
              const Text('把下面这段报错截图发给开发者，即可精确定位问题：',
                  style: TextStyle(fontSize: 12, color: Color(0xFF8C8A82))),
              const SizedBox(height: 10),
              Expanded(
                child: SingleChildScrollView(
                  child: SelectableText(text,
                      style: const TextStyle(
                          fontSize: 12, height: 1.4, color: Color(0xFF3B2E1C))),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context, rootNavigator: true)
                      .popUntil((r) => r.isFirst),
                  child: const Text('返回首页'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class XingqiongApp extends StatelessWidget {
  const XingqiongApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppState()..load(),
      child: Consumer<AppState>(
        builder: (context, state, _) {
          return MaterialApp(
            title: '星穹文库',
            debugShowCheckedModeBanner: false,
            theme: state.theme.material(),
            locale: const Locale('zh', 'CN'),
            supportedLocales: const [
              Locale('zh', 'CN'),
              Locale('ja'),
              Locale('en')
            ],
            home: const HomePage(),
          );
        },
      ),
    );
  }
}
