import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/app_state.dart';
import 'pages/home_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const XingqiongApp());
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
