import 'package:flutter/material.dart';

/// 设计基调：奶白底、细网格、黑墨、胶囊底部导航（灵感来自 Wenku8_Flutter 的视觉语言）。
class AppTheme {
  final String id;
  final String name;
  final String tagline;
  final bool isDark;
  final Color scaffoldBg;
  final Color surface;
  final Color ink;
  final Color sub;
  final Color line;
  final Color readerBg;
  final Color readerInk;
  final Color readerSub;

  const AppTheme({
    required this.id,
    required this.name,
    required this.tagline,
    required this.isDark,
    required this.scaffoldBg,
    required this.surface,
    required this.ink,
    required this.sub,
    required this.line,
    required this.readerBg,
    required this.readerInk,
    required this.readerSub,
  });

  static const List<AppTheme> all = [
    AppTheme(
      id: 'milk',
      name: '磨砂玻璃',
      tagline: '奶白玻璃 · 默认',
      isDark: false,
      scaffoldBg: Color(0xFFF2F0EB),
      surface: Color(0xFFFFFFFF),
      ink: Color(0xFF171614),
      sub: Color(0xFF8C8A82),
      line: Color(0xFFE4E2DB),
      readerBg: Color(0xFFF2F0EB),
      readerInk: Color(0xFF1A1916),
      readerSub: Color(0xFF77756D),
    ),
    AppTheme(
      id: 'parchment',
      name: '羊皮纸',
      tagline: '暖黄 · 护眼',
      isDark: false,
      scaffoldBg: Color(0xFFEFE6D2),
      surface: Color(0xFFFBF5E6),
      ink: Color(0xFF3E2F1D),
      sub: Color(0xFF8A7A5C),
      line: Color(0xFFDDD0B4),
      readerBg: Color(0xFFF4ECDA),
      readerInk: Color(0xFF3B2E1C),
      readerSub: Color(0xFF7C6C50),
    ),
    AppTheme(
      id: 'night',
      name: '墨夜',
      tagline: '暗色 · 深夜',
      isDark: true,
      scaffoldBg: Color(0xFF131315),
      surface: Color(0xFF1E1E22),
      ink: Color(0xFFD6D3CB),
      sub: Color(0xFF8B8984),
      line: Color(0xFF2C2C31),
      readerBg: Color(0xFF141416),
      readerInk: Color(0xFFB9B6AD),
      readerSub: Color(0xFF6E6C66),
    ),
    AppTheme(
      id: 'mint',
      name: '护眼青',
      tagline: '青绿 · 舒缓',
      isDark: false,
      scaffoldBg: Color(0xFFDCE8DC),
      surface: Color(0xFFEAF3EA),
      ink: Color(0xFF22312A),
      sub: Color(0xFF6F8477),
      line: Color(0xFFC4D4C5),
      readerBg: Color(0xFFCFE2D0),
      readerInk: Color(0xFF20332A),
      readerSub: Color(0xFF5E7263),
    ),
    AppTheme(
      id: 'white',
      name: '素白',
      tagline: '纯净 · 极简',
      isDark: false,
      scaffoldBg: Color(0xFFFFFFFF),
      surface: Color(0xFFFFFFFF),
      ink: Color(0xFF161616),
      sub: Color(0xFF8E8E8E),
      line: Color(0xFFE9E9E9),
      readerBg: Color(0xFFFFFFFF),
      readerInk: Color(0xFF1A1A1A),
      readerSub: Color(0xFF7A7A7A),
    ),
  ];

  static AppTheme byId(String id) =>
      all.firstWhere((t) => t.id == id, orElse: () => all.first);

  ThemeData material() {
    final scheme = ColorScheme.fromSeed(
      seedColor: isDark ? const Color(0xFF5C7CFF) : const Color(0xFF171614),
      brightness: isDark ? Brightness.dark : Brightness.light,
      surface: surface,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      splashFactory: InkSparkle.splashFactory,
      textTheme: TextTheme(
        bodyMedium: TextStyle(color: ink, height: 1.45),
        bodySmall: TextStyle(color: sub, height: 1.4),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBg,
        foregroundColor: ink,
        elevation: 0,
        centerTitle: false,
      ),
    );
  }
}
