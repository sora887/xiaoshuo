import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/book.dart';
import '../models/source.dart';
import '../sources/local_import.dart';
import '../sources/source_manager.dart';
import 'app_theme.dart';

enum WallpaperFit { cover, fill, stretch, center, tile }

String wallpaperFitLabel(WallpaperFit f) => switch (f) {
      WallpaperFit.cover => '裁切填充（cover）',
      WallpaperFit.fill => '拉伸充满（fill）',
      WallpaperFit.stretch => '强制拉伸',
      WallpaperFit.center => '居中原始大小',
      WallpaperFit.tile => '平铺',
    };

class AppState extends ChangeNotifier {
  AppTheme theme = AppTheme.all.first;
  double readerFontSize = 18;
  double readerLineHeight = 1.8;
  double readerParaSpacing = 16;

  String? wallpaperPath; // 自定义壁纸绝对路径
  WallpaperFit wallpaperFit = WallpaperFit.cover;
  double wallpaperBlur = 12; // 磨砂玻璃模糊度
  bool wallpaperEnabled = false;

  final List<BookMeta> shelf = [];
  final List<String> searchHistory = [];
  final List<SourceRule> customRules = []; // 用户自定义/编辑过的规则源
  final Set<String> disabledSourceIds = {};
  final Set<String> enabledRuleIds = {};

  final SourceManager sourceManager = SourceManager();
  final LocalLibrary localLibrary = LocalLibrary();
  SharedPreferences? _prefs;

  bool get loaded => _prefs != null;

  // ---- 持久化 -------------------------------------------------------------
  Future<void> load() async {
    _prefs ??= await SharedPreferences.getInstance();
    final p = _prefs!;
    theme = AppTheme.byId(p.getString('themeId') ?? 'milk');
    readerFontSize = p.getDouble('readerFontSize') ?? 18;
    readerLineHeight = p.getDouble('readerLineHeight') ?? 1.8;
    readerParaSpacing = p.getDouble('readerParaSpacing') ?? 16;
    wallpaperPath = p.getString('wallpaperPath');
    wallpaperFit = WallpaperFit.values[p.getInt('wallpaperFit') ?? 0];
    wallpaperBlur = p.getDouble('wallpaperBlur') ?? 12;
    wallpaperEnabled = p.getBool('wallpaperEnabled') ?? false;

    shelf
      ..clear()
      ..addAll((p.getStringList('shelf') ?? const [])
          .map(BookMeta.decode)
          .where((b) => b.title.isNotEmpty));
    searchHistory
      ..clear()
      ..addAll(p.getStringList('searchHistory') ?? const []);
    customRules
      ..clear()
      ..addAll((p.getStringList('customRules') ?? const [])
          .map(ruleFromJson)
          .where((r) => r.name.isNotEmpty));
    disabledSourceIds
      ..clear()
      ..addAll(p.getStringList('disabledSourceIds') ?? const []);
    enabledRuleIds
      ..clear()
      ..addAll(p.getStringList('enabledRuleIds') ?? const []);
    notifyListeners();
  }

  Future<void> _save() async {
    final p = _prefs;
    if (p == null) return;
    await p.setString('themeId', theme.id);
    await p.setDouble('readerFontSize', readerFontSize);
    await p.setDouble('readerLineHeight', readerLineHeight);
    await p.setDouble('readerParaSpacing', readerParaSpacing);
    await p.setString('wallpaperPath', wallpaperPath ?? '');
    await p.setInt('wallpaperFit', wallpaperFit.index);
    await p.setDouble('wallpaperBlur', wallpaperBlur);
    await p.setBool('wallpaperEnabled', wallpaperEnabled);
    await p.setStringList('shelf', shelf.map((b) => b.encode()).toList());
    await p.setStringList('searchHistory', searchHistory);
    await p.setStringList('customRules', customRules.map(ruleToJson).toList());
    await p.setStringList('disabledSourceIds', disabledSourceIds.toList());
    await p.setStringList('enabledRuleIds', enabledRuleIds.toList());
  }

  Future<void> persist() async {
    notifyListeners();
    await _save();
  }

  // ---- 主题与阅读设置 -----------------------------------------------------
  void setTheme(String id) {
    theme = AppTheme.byId(id);
    persist();
  }

  void setReader({double? fontSize, double? lineHeight, double? paraSpacing}) {
    if (fontSize != null) readerFontSize = fontSize;
    if (lineHeight != null) readerLineHeight = lineHeight;
    if (paraSpacing != null) readerParaSpacing = paraSpacing;
    persist();
  }

  // ---- 壁纸 ---------------------------------------------------------------
  Future<void> setWallpaper(String imagePath) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/wallpaper');
    if (!await dir.exists()) await dir.create(recursive: true);
    final dst = '${dir.path}/bg_${DateTime.now().millisecondsSinceEpoch}.jpg';
    await File(imagePath).copy(dst);
    wallpaperPath = dst;
    wallpaperEnabled = true;
    await persist();
  }

  void setWallpaperOptions({WallpaperFit? fit, double? blur, bool? enabled}) {
    if (fit != null) wallpaperFit = fit;
    if (blur != null) wallpaperBlur = blur;
    if (enabled != null) wallpaperEnabled = enabled;
    persist();
  }

  void clearWallpaper() {
    wallpaperPath = null;
    wallpaperEnabled = false;
    persist();
  }

  // ---- 书源 ---------------------------------------------------------------
  List<BookSource> allSources() {
    final out = <BookSource>[...sourceManager.builtin()];
    for (final r in allRules()) {
      out.add(sourceManager.ofRule(r));
    }
    return out;
  }

  /// 全部规则源；自定义规则与内置规则 id 相同时，自定义优先（避免重复条目）。
  List<SourceRule> allRules() {
    final map = <String, SourceRule>{};
    for (final r in sourceManager.defaultRules()) {
      map[r.id] = r;
    }
    for (final r in customRules) {
      map[r.id] = r;
    }
    return map.values.toList();
  }

  bool isRuleEnabled(String id) =>
      enabledRuleIds.contains(id) || (!disabledSourceIds.contains(id));

  void setRuleEnabled(String id, bool enabled) {
    if (enabled) {
      enabledRuleIds.add(id);
      disabledSourceIds.remove(id);
    } else {
      disabledSourceIds.add(id);
      enabledRuleIds.remove(id);
    }
    persist();
  }

  bool isSourceEnabled(BookSource s) {
    if (s is RuleSource) return isRuleEnabled(s.id);
    return !disabledSourceIds.contains(s.id);
  }

  void setSourceEnabled(String id, bool enabled) {
    if (enabled) {
      disabledSourceIds.remove(id);
    } else {
      disabledSourceIds.add(id);
    }
    persist();
  }

  void upsertRule(SourceRule rule) {
    final i = customRules.indexWhere((r) => r.id == rule.id);
    if (i >= 0) {
      customRules[i] = rule;
    } else {
      customRules.add(rule);
    }
    persist();
  }

  /// 批量导入书源（自动去重 id，返回真正新增的数量）。
  int importRules(List<SourceRule> rules) {
    var n = 0;
    for (final r in rules) {
      final exists =
          customRules.any((x) => x.id == r.id) || sourceManager.defaultRules().any((x) => x.id == r.id);
      if (exists) continue;
      customRules.add(r);
      n++;
    }
    if (n > 0) persist();
    return n;
  }

  void deleteRule(String id) {
    customRules.removeWhere((r) => r.id == id);
    disabledSourceIds.remove(id);
    enabledRuleIds.remove(id);
    persist();
  }

  /// 当前参与搜索的源。
  List<BookSource> enabledSources() =>
      allSources().where(isSourceEnabled).toList();

  /// 跨源搜索，返回按源分组的结果；单源异常不影响其它源。
  Future<List<SearchResult>> search(String keyword) async {
    if (keyword.trim().isEmpty) return [];
    if (!searchHistory.contains(keyword)) {
      searchHistory.insert(0, keyword);
      if (searchHistory.length > 20) searchHistory.removeLast();
      await persist();
    }
    final sources = enabledSources();
    final results = await Future.wait(sources.map((s) async {
      try {
        return await s.search(keyword.trim());
      } catch (_) {
        return <SearchResult>[];
      }
    }));
    return [for (final r in results) ...r];
  }

  // ---- 书架 ---------------------------------------------------------------
  bool inShelf(String bookId) => shelf.any((b) => b.id == bookId);

  void addToShelf(BookMeta book) {
    if (inShelf(book.id)) return;
    shelf.insert(0, book);
    persist();
  }

  void removeFromShelf(String bookId) {
    shelf.removeWhere((b) => b.id == bookId);
    persist();
  }

  BookMeta? bookById(String bookId) {
    for (final b in shelf) {
      if (b.id == bookId) return b;
    }
    return null;
  }

  void updateBook(BookMeta book) {
    final i = shelf.indexWhere((b) => b.id == book.id);
    if (i >= 0) shelf[i] = book;
    persist();
  }

  void updateProgress(String bookId, int chapterIndex, double progress) {
    final i = shelf.indexWhere((b) => b.id == bookId);
    if (i >= 0) {
      shelf[i] = shelf[i].copyWith(chapterIndex: chapterIndex, progress: progress);
      persist();
    }
  }
}
