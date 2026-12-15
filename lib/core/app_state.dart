import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/book.dart';
import '../models/search_report.dart';
import '../models/source.dart';
import '../sources/builtin_books.dart';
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
  String? lastDiag; // 最近一次运行时报错（诊断用）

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
    lastDiag = p.getString('lastDiag');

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

    // 在线站点普遍反爬/关站：默认全部关闭，避免每次搜索刷一屏失败。
    // 用户可在「书源管理」里按需单独启用（启用是显式动作）。
    if (!p.containsKey('sourcesInitialized')) {
      for (final s in allSources()) {
        disabledSourceIds.add(s.id);
      }
      await p.setBool('sourcesInitialized', true);
      // 必须持久化，否则下次启动会重新读回空列表、在线源又被打开。
      await p.setStringList('disabledSourceIds', disabledSourceIds.toList());
    }

    // 内置公版书：首次启动自动导入书架，装上就能读、就能搜到结果。
    if (!p.containsKey('builtinBooksImported')) {
      try {
        final books = await loadBuiltinBooks(localLibrary);
        for (final b in books) {
          if (!inShelf(b.id)) shelf.insert(0, b);
        }
        await p.setBool('builtinBooksImported', true);
        await p.setStringList('shelf', shelf.map((b) => b.encode()).toList());
      } catch (_) {
        // 内置书解析失败不影响其它功能。
      }
    }
    notifyListeners();
  }

  /// 清空诊断记录（用户复制完报错后调用）。
  Future<void> clearDiag() async {
    lastDiag = null;
    final p = _prefs;
    if (p != null) await p.remove('lastDiag');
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
      final exists = customRules.any((x) => x.id == r.id) ||
          sourceManager.defaultRules().any((x) => x.id == r.id);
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

  /// 当前参与自动搜索的源；已知关站源不参与，避免无意义等待。
  List<BookSource> enabledSources() =>
      allSources().where((s) => isSourceEnabled(s) && s.isAvailable).toList();

  /// 流式跨源搜索：每个源完成即推送状态，单源异常/超时不影响其它源。
  Stream<SearchUpdate> searchStream(String keyword) {
    final query = keyword.trim();
    final controller = StreamController<SearchUpdate>();
    if (query.isEmpty) {
      controller.close();
      return controller.stream;
    }

    if (!searchHistory.contains(query)) {
      searchHistory.insert(0, query);
      if (searchHistory.length > 20) searchHistory.removeLast();
      unawaited(persist());
    }

    // 本地书架始终参与搜索，不依赖网络。
    final q = query.toLowerCase();
    final localResults = <SearchResult>[];
    for (final b in shelf) {
      final inMeta = b.title.toLowerCase().contains(q) ||
          b.author.toLowerCase().contains(q);
      final inChapters =
          b.chapters.any((c) => c.title.toLowerCase().contains(q));
      if (inMeta || inChapters) {
        localResults.add(SearchResult(
          sourceId: 'local',
          bookId: b.id,
          title: b.title,
          author: b.author,
          cover: b.cover,
          intro: b.intro,
          extra: inChapters ? '匹配章节目录' : '书架中的书籍',
        ));
      }
    }
    controller.add(SearchUpdate(
      sourceId: 'local',
      sourceName: '本地书架',
      status:
          localResults.isEmpty ? SearchStatus.skipped : SearchStatus.success,
      results: localResults,
      error: localResults.isEmpty ? '本地书架没有匹配书籍' : null,
    ));

    final sources = enabledSources();
    var pending = sources.length;
    void onSourceDone() {
      pending--;
      if (pending <= 0 && !controller.isClosed) controller.close();
    }

    for (final source in sources) {
      unawaited(_searchOne(source, query, controller, onSourceDone));
    }
    if (sources.isEmpty && !controller.isClosed) controller.close();
    return controller.stream;
  }

  Future<void> _searchOne(BookSource source, String query,
      StreamController<SearchUpdate> out, void Function() onDone) async {
    final sw = Stopwatch()..start();
    try {
      // 一条规则要轮试多个域名，命中 Cloudflare 时还要走 WebView（浏览器内核），
      // 总预算给到 26 秒，否则域名轮试/验证还没跑完就被外层掐死。
      final results =
          await source.search(query).timeout(const Duration(seconds: 26));
      if (!out.isClosed) {
        out.add(SearchUpdate(
          sourceId: source.id,
          sourceName: source.name,
          status: results.isEmpty ? SearchStatus.error : SearchStatus.success,
          results: results,
          error: results.isEmpty ? '没有匹配结果（规则可能已失效）' : null,
          elapsed: sw.elapsed,
        ));
      }
    } catch (e) {
      if (!out.isClosed) {
        out.add(SearchUpdate(
          sourceId: source.id,
          sourceName: source.name,
          status: SearchStatus.error,
          error: _friendlyError(e),
          elapsed: sw.elapsed,
        ));
      }
    } finally {
      sw.stop();
      onDone();
    }
  }

  String _friendlyError(Object e) {
    final text = e.toString();
    if (text.contains('TimeoutException') || text.contains('timeout'))
      return '请求超时（26 秒，域名轮试未全部完成）';
    if (text.contains('HTTP 403')) return '站点拒绝访问（HTTP 403，可能触发反爬）';
    if (text.contains('HTTP 404')) return '搜索地址不存在（HTTP 404，规则或域名可能变更）';
    if (text.contains('SocketException') || text.contains('Failed host lookup'))
      return '网络连接失败，请检查网络或代理';
    if (text.contains('人机验证') || text.contains('Just a moment'))
      return '触发人机验证，请稍后重试或换源';
    // 域名轮试的逐域名原因原样透出（"书源名｜域名1：403反爬；域名2：超时"）。
    if (text.contains('｜')) {
      final body = text.contains('Exception: ')
          ? text.substring(text.indexOf('Exception: ') + 11)
          : text;
      return body.length > 120 ? '${body.substring(0, 120)}…' : body;
    }
    return text.length > 100 ? '${text.substring(0, 100)}…' : text;
  }

  /// 兼容旧调用：收集完整报告。
  Future<List<SearchResult>> search(String keyword) async {
    final out = <SearchResult>[];
    await for (final update in searchStream(keyword)) {
      out.addAll(update.results);
    }
    return out;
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
      shelf[i] =
          shelf[i].copyWith(chapterIndex: chapterIndex, progress: progress);
      persist();
    }
  }
}
