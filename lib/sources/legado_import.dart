import 'dart:convert';

import '../models/source.dart';

/// 源阅读 / 阅读（Legado）书源 JSON → 本 App 的规则源。
///
/// 兼容三种常见格式：
///  1. Legado（阅读）：`bookSourceName` / `ruleSearch` / `ruleBookInfo` / `ruleContent`
///  2. 源阅读（iFeng）：`name` / `rules.search` / `rules.book`
///  3. 简化格式：直接给 url + search/book/content 选择器
///
/// 注意：依赖 JS 规则（`@js:`）或 JSONPath（`$...`）的源本 App 不支持，会被跳过并说明原因。

/// 转换结果：可用规则 + 被跳过的源及原因。
class LegadoConvertResult {
  final List<SourceRule> rules;
  final List<String> skipped;
  const LegadoConvertResult(this.rules, this.skipped);
}

/// legado 选择器 → CSS 选择器 + 取值属性。
/// 返回 null 表示该选择器依赖 JS / JSONPath / 复杂模板，本 App 不支持。
({String css, String attr})? convSel(String raw) {
  final s0 = raw.trim();
  if (s0.isEmpty) return (css: '', attr: '');
  if (s0.contains('@js:') || s0.contains('@css:')) return null;
  if (s0.contains(r'$')) return null; // JSONPath
  if (s0.contains('[') || s0.contains(']')) return null; // XPath
  if (RegExp(r'[\u4e00-\u9fff]').hasMatch(s0)) return null; // 含中文的复杂链式选择器

  final parts = s0.split('@');
  final head = parts.first.trim();
  if (head.isEmpty) return null;

  final css = <String>[_cssPart(head)];
  var attr = '';
  for (final p in parts.skip(1)) {
    final t = p.trim();
    if (t.isEmpty) continue;
    if (t == 'text') break;
    if (t.startsWith('text.')) {
      css.add(_cssPart(t.substring(5)));
      continue;
    }
    if (t.startsWith('tag.')) {
      css.add(_cssPart(t.substring(4)));
      continue;
    }
    if (t.startsWith('class.')) {
      css.add(_cssPart(t.substring(6)));
      continue;
    }
    if (t.startsWith('id.')) {
      css.add(_cssPart(t.substring(3)));
      continue;
    }
    // 其余按属性处理：@src / @href / @data-bid …
    attr = t.replaceAll(RegExp(r'\.-?\d+$'), '');
    break;
  }
  if (css.join(' ').trim().isEmpty) return null;
  return (css: css.join(' ').trim(), attr: attr);
}

/// 处理 `class.x` / `id.x` / `tag.x` 写法与末尾的 `.0` / `.-1` 序号。
String _cssPart(String s) {
  var t = s.trim();
  if (t.startsWith('class.')) {
    t = '.${t.substring(6)}';
  } else if (t.startsWith('id.')) {
    t = '#${t.substring(3)}';
  } else if (t.startsWith('tag.')) {
    t = t.substring(4);
  }
  // 去掉末尾序号
  t = t.replaceAll(RegExp(r'\.-?\d+$'), '');
  return t.trim();
}

String _s(dynamic v) => v == null ? '' : v.toString().trim();

/// 从 map 里按候选 key 取第一个非空字符串。
String _pick(Map<String, dynamic> m, List<String> keys) {
  for (final k in keys) {
    final v = _s(m[k]);
    if (v.isNotEmpty) return v;
  }
  return '';
}

Map<String, dynamic> _sub(dynamic v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return v.map((k, val) => MapEntry(k.toString(), val));
  return const {};
}

/// 归一化编码名。
String _charset(String raw) {
  final s = raw.toLowerCase().replaceAll('-', '').replaceAll('_', '');
  if (s.contains('gb')) return 'gbk';
  return 'utf8';
}

/// 单个书源 JSON → SourceRule；解析不出来返回 null，reason 说明原因。
({SourceRule? rule, String? reason}) legadoToRule(Map<String, dynamic> j,
    {String? fallbackId}) {
  final name = _pick(j, ['bookSourceName', 'name', 'title', 'sourceName']);
  final base =
      _pick(j, ['bookSourceUrl', 'url', 'baseUrl', 'homepage', 'siteUrl']);
  if (name.isEmpty || base.isEmpty) return (rule: null, reason: '缺少名称或地址');

  final ruleSearch = _sub(
      j['ruleSearch'] ?? j['rules']?['search'] ?? j['search'] ?? j['rules']);
  final ruleBook =
      _sub(j['ruleBookInfo'] ?? j['rules']?['book'] ?? j['book'] ?? j['rules']);
  final ruleContent = _sub(
      j['ruleContent'] ?? j['rules']?['content'] ?? j['content'] ?? j['rules']);

  // 搜索地址
  var searchUrl = _pick(j, ['searchUrl', 'search_url', 'searchURL']);
  if (searchUrl.contains('@js:') || searchUrl.contains(r'$')) {
    return (rule: null, reason: '搜索地址依赖 JS/JSONPath');
  }
  if (searchUrl.contains("{'method'") || searchUrl.contains('"method"')) {
    return (rule: null, reason: '搜索需要 POST 请求');
  }
  searchUrl = searchUrl
      .replaceAll('{{key}}', '{kw}')
      .replaceAll('{{page}}', '{page}')
      .replaceAll('{{bookUrl}}', '{bookUrl}')
      .replaceAll('{{chapterUrl}}', '{chapterUrl}');
  if (searchUrl.isEmpty) searchUrl = '/search.php?keyword={kw}';

  final searchList =
      _pick(ruleSearch, ['bookList', 'book_list', 'list', 'searchList']);
  final title = _pick(ruleSearch, ['name', 'title', 'bookName']);
  final author = _pick(ruleSearch, ['author', 'authorName']);
  final bookUrl = _pick(ruleSearch, ['bookUrl', 'book_url', 'url', 'href']);
  final intro = _pick(ruleSearch, ['intro', 'introText', 'description']);
  final cover =
      _pick(ruleSearch, ['coverUrl', 'cover_url', 'cover', 'coverImg']);

  final sList = convSel(searchList);
  if (sList == null) return (rule: null, reason: '结果列表依赖 JS/JSONPath');
  final sTitle = convSel(title);
  if (sTitle == null) return (rule: null, reason: '书名选择器依赖 JS/JSONPath');
  final sBookUrl = convSel(bookUrl.isEmpty ? title : bookUrl);
  if (sBookUrl == null) return (rule: null, reason: '书籍链接依赖 JS/JSONPath');
  if (sBookUrl.css.contains('{{')) return (rule: null, reason: '书籍链接依赖模板变量');
  final sAuthor = convSel(author);
  final sIntro = convSel(intro);
  final sCover = convSel(cover);

  // 目录
  var tocList = _pick(ruleBook,
      ['chapterList', 'chapter_list', 'toc', 'tocList', 'chapterListSelector']);
  if (tocList.isEmpty) tocList = _pick(ruleContent, ['chapterList', 'toc']);
  final sToc = convSel(tocList);
  if (sToc == null) return (rule: null, reason: '目录依赖 JS/JSONPath');
  final chapterName = _pick(ruleBook, ['chapterName', 'chapter_name']);
  final sChapterName = convSel(chapterName.isEmpty ? 'a' : chapterName);

  var tocUrl = _pick(ruleBook, ['tocUrl', 'toc_url']);
  if (tocUrl.isEmpty) {
    tocUrl = '{bookUrl}';
  } else {
    if (tocUrl.contains('@js:')) return (rule: null, reason: '目录地址依赖 JS');
    tocUrl = tocUrl
        .replaceAll('{{bookUrl}}', '{bookUrl}')
        .replaceAll('{{page}}', '{page}');
  }

  // 正文
  var contentSel =
      _pick(ruleContent, ['content', 'contentSel', 'text', 'chapterContent']);
  if (contentSel.isEmpty) contentSel = '#content';
  final sContent = convSel(contentSel);
  if (sContent == null) return (rule: null, reason: '正文依赖 JS/JSONPath');
  // nextContentUrl 是「下一页」规则，本 App 不做正文分页，忽略。
  var contentUrl = _pick(ruleContent, ['contentUrl']);
  if (contentUrl.isEmpty) contentUrl = '{chapterUrl}';

  final explicitId = _pick(j, ['bookSourceId', 'id']);
  return (
    rule: SourceRule(
      id: fallbackId ??
          (explicitId.isEmpty
              ? 'lg_${DateTime.now().microsecondsSinceEpoch}'
              : explicitId),
      name: name,
      base: base,
      charset: _charset(
          _pick(j, ['bookSourceCharset', 'charset', 'bookSourceEncoding'])),
      searchUrl: searchUrl,
      searchListSel: sList.css.isEmpty ? '.result-item' : sList.css,
      titleSel: sTitle.css.isEmpty ? 'h3 a' : sTitle.css,
      authorSel: sAuthor?.css ?? '',
      coverSel: sCover?.css ?? '',
      coverAttr: (sCover?.attr.isNotEmpty ?? false) ? sCover!.attr : 'src',
      bookUrlSel: sBookUrl.css.isEmpty ? sTitle.css : sBookUrl.css,
      introSel: sIntro?.css ?? '',
      tocUrl: tocUrl,
      tocListSel: sToc.css.isEmpty ? '#list dd a' : sToc.css,
      chapterSel:
          sChapterName?.css.isNotEmpty ?? false ? sChapterName!.css : 'a',
      contentUrl: contentUrl,
      contentSel: sContent.css.isEmpty ? '#content' : sContent.css,
    ),
    reason: null,
  );
}

/// 解析整份书源文件（数组 / {"sources":[…]} / 单个对象）。
LegadoConvertResult parseLegadoJson(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) throw Exception('内容为空');
  final decoded = jsonDecode(trimmed);
  List<dynamic> list;
  if (decoded is List) {
    list = decoded;
  } else if (decoded is Map<String, dynamic>) {
    final arr =
        decoded['sources'] ?? decoded['bookSourceGroup'] ?? decoded['data'];
    list = arr is List ? arr : [decoded];
  } else {
    throw Exception('无法识别的书源格式');
  }

  final rules = <SourceRule>[];
  final skipped = <String>[];
  final batch = DateTime.now().millisecondsSinceEpoch;
  var i = 0;
  for (final item in list) {
    if (item is! Map) continue;
    final m = item.map((k, v) => MapEntry(k.toString(), v));
    final res = legadoToRule(m, fallbackId: 'lg${batch}_${i++}');
    if (res.rule != null) {
      rules.add(res.rule!);
    } else {
      final nm = _pick(m, ['bookSourceName', 'name', 'title']);
      skipped.add('${nm.isEmpty ? '未命名' : nm}（${res.reason ?? "无法解析"}）');
    }
  }
  if (rules.isEmpty) {
    throw Exception(skipped.isEmpty
        ? '没有解析到任何有效书源'
        : '没有可用书源；被跳过 ${skipped.length} 个：${skipped.take(3).join("、")}');
  }
  return LegadoConvertResult(rules, skipped);
}
