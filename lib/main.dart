import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app_state.dart';
import 'core/webview_fetch.dart';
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
    final stackLines = details.stack.toString().split('\n').take(10).join('\n');
    final text = '${details.exception}\n\n$stackLines';
    return Material(
      color: const Color(0xFFFFF7F5),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 340),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFB4553F).withOpacity(0.35)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('页面出错了',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFB4553F))),
            const SizedBox(height: 4),
            const Text('截图发给开发者即可定位；「我的 → 诊断信息」也有记录：',
                style: TextStyle(fontSize: 11.5, color: Color(0xFF8C8A82))),
            const SizedBox(height: 8),
            Flexible(
              child: SingleChildScrollView(
                child: SelectableText(text,
                    style: const TextStyle(
                        fontSize: 12, height: 1.4, color: Color(0xFF3B2E1C))),
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: () => Navigator.of(context, rootNavigator: true)
                  .popUntil((r) => r.isFirst),
              child: const Text('返回首页'),
            ),
          ],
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
            navigatorKey: appNavigatorKey,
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
