import 'dart:convert';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as parser;

import '../core/utils.dart';
import 'book.dart';

/// 书源类型。
enum SourceKind { lightNovel, webNovel, custom }

String kindLabel(SourceKind k) => switch (k) {
      SourceKind.lightNovel => '轻小说',
      SourceKind.webNovel => '网文 / 刘备文',
      SourceKind.custom => '自定义规则源',
    };

/// 书源统一接口。
abstract class BookSource {
  String get id;
  String get name;
  String get description;
  SourceKind get kind;
  String? get homepage;

  /// 站点是否已知可用。关站源保留在列表中供说明，但不参与自动搜索。
  bool get isAvailable => true;

  /// 搜索；抛出异常由上层捕获并展示。
  Future<List<SearchResult>> search(String keyword);

  /// 获取书籍详情与章节目录（会把 chapters 填入返回的 BookMeta）。
  Future<BookMeta> detail(SearchResult r);

  /// 获取章节正文。
  Future<String> chapterContent(BookMeta book, Chapter chapter);

  /// 是否支持整本下载（如爱下电子书这类下载站）。
  bool get supportsFullDownload => false;

  /// 整本下载并返回全文（仅 supportsFullDownload 为 true 的源实现）。
  Future<String> downloadText(SearchResult r) async {
    throw UnsupportedError('该源不支持整本下载');
  }
}

// ---------------------------------------------------------------------------
// 规则源：用户可自定义 URL 模板 + CSS 选择器，随时换源。
// ---------------------------------------------------------------------------

class SourceRule {
  final String id;
  final String name;
  final String base; // 以 / 结尾
  final String charset; // utf8 | gbk
  final String searchUrl; // 含 {kw}
  final String searchListSel;
  final String titleSel;
  final String authorSel;
  final String coverSel; // 可为空；取 @src
  final String coverAttr;
  final String bookUrlSel; // 取 @href
  final String introSel;
  final String tocUrl; // 含 {bookUrl}
  final String tocListSel;
  final String chapterSel; // 章节 a 选择器，文本=标题，@href=章节地址
  final String contentUrl; // 含 {chapterUrl}
  final String contentSel; // 正文容器

  const SourceRule({
    required this.id,
    required this.name,
    required this.base,
    required this.charset,
    required this.searchUrl,
    required this.searchListSel,
    required this.titleSel,
    required this.authorSel,
    required this.coverSel,
    required this.coverAttr,
    required this.bookUrlSel,
    required this.introSel,
    required this.tocUrl,
    required this.tocListSel,
    required this.chapterSel,
    required this.contentUrl,
    required this.contentSel,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'base': base,
        'charset': charset,
        'searchUrl': searchUrl,
        'searchListSel': searchListSel,
        'titleSel': titleSel,
        'authorSel': authorSel,
        'coverSel': coverSel,
        'coverAttr': coverAttr,
        'bookUrlSel': bookUrlSel,
        'introSel': introSel,
        'tocUrl': tocUrl,
        'tocListSel': tocListSel,
        'chapterSel': chapterSel,
        'contentUrl': contentUrl,
        'contentSel': contentSel,
      };

  factory SourceRule.fromJson(Map<String, dynamic> j) => SourceRule(
        id: j['id'] as String,
        name: j['name'] as String,
        base: j['base'] as String,
        charset: j['charset'] as String? ?? 'utf8',
        searchUrl: j['searchUrl'] as String? ?? '',
        searchListSel: j['searchListSel'] as String? ?? '',
        titleSel: j['titleSel'] as String? ?? '',
        authorSel: j['authorSel'] as String? ?? '',
        coverSel: j['coverSel'] as String? ?? '',
        coverAttr: j['coverAttr'] as String? ?? 'src',
        bookUrlSel: j['bookUrlSel'] as String? ?? '',
        introSel: j['introSel'] as String? ?? '',
        tocUrl: j['tocUrl'] as String? ?? '',
        tocListSel: j['tocListSel'] as String? ?? '',
        chapterSel: j['chapterSel'] as String? ?? '',
        contentUrl: j['contentUrl'] as String? ?? '',
        contentSel: j['contentSel'] as String? ?? '',
      );
}

/// 多备选选择器：'a|b|c' 依次尝试，取第一个非空结果。
List<String> _selList(String sel) =>
    sel.split('|').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

String _pick(dom.Element e, String sel, String attr) {
  for (final s in _selList(sel)) {
    if (s.isEmpty) continue;
    final el = e.querySelector(s);
    if (el == null) continue;
    final v =
        attr.isNotEmpty ? (el.attributes[attr]?.trim() ?? '') : el.text.trim();
    if (v.isNotEmpty) return v;
  }
  return '';
}

/// 通用规则源实现。缺失字段时按保守方式兜底，避免崩溃。
class RuleSource extends BookSource {
  final SourceRule rule;
  RuleSource(this.rule);

  @override
  String get id => rule.id;
  @override
  String get name => rule.name;
  @override
  String get description => '规则源 · ${bases.first}';
  @override
  SourceKind get kind => SourceKind.custom;
  @override
  String? get homepage => bases.first;

  /// 支持多个域名（逗号分隔），逐个尝试直到成功——小说站换域名极频繁。
  List<String> get bases => rule.base
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList()
      .map((s) => s.endsWith('/') ? s : '$s/')
      .toList();

  String abs(String u, [String? base]) => resolveUrl(base ?? bases.first, u);

  /// 依次尝试所有域名，返回第一个成功的结果。
  /// 每个域名限时 4 秒，失败原因逐域名记录——报错要能告诉用户哪个域名、
  /// 为什么挂了，而不是一句笼统的"所有域名均失败"。
  Future<T> _tryAll<T>(Future<T> Function(String base) run,
      {Duration perDomain = const Duration(seconds: 14)}) async {
    final reasons = <String>[];
    for (final b in bases) {
      final host = Uri.tryParse(b)?.host ?? b;
      try {
        return await run(b).timeout(perDomain);
      } catch (e) {
        reasons.add('$host：${_shortErr(e)}');
      }
    }
    throw Exception('${rule.name}｜${reasons.join('；')}');
  }

  static String _shortErr(Object e) {
    final t = e.toString();
    if (t.contains('TimeoutException') || t.contains('timeout')) return '超时';
    if (t.contains('HTTP 403')) return '403反爬';
    if (t.contains('HTTP 404')) return '404路径不存在';
    if (t.contains('HTTP 5')) return '站点服务异常';
    if (t.contains('Handshake') || t.contains('handshake')) return 'TLS握手失败';
    if (t.contains('Connection refused')) return '连接被拒';
    if (t.contains('Connection reset') || t.contains('Failed host lookup')) {
      return '域名可能已失效';
    }
    if (t.contains('未匹配到结果') || t.contains('未匹配')) return '页面能打开但规则没匹配';
    return t.length > 40 ? '${t.substring(0, 40)}…' : t;
  }

  Future<String> _fetch(String url,
      {String? referer, Duration? timeout}) async {
    // 走智能抓取：HTTP 被 403/Cloudflare 拦时自动切 WebView 浏览器内核。
    final html = await fetchHtmlSmart(url,
        charset: rule.charset,
        referer: referer ?? bases.first,
        timeout: timeout ?? const Duration(seconds: 6));
    if (html.isEmpty) throw Exception('源 $name 返回空内容');
    return html;
  }

  dom.Document _doc(String html) => parser.parse(html);

  // —— 全站通用兜底：笔趣阁系大多是帝国CMS，搜索路径/结构高度一致 ——
  static const _defSearchTpl = [
    '/search.php?keyword={kw}',
    '/modules/article/search.php?searchkey={kw}',
    '/search.php?searchkey={kw}',
    '/search.html?searchtype=all&keyword={kw}',
    '/so.php?keyword={kw}',
    '/search?keyword={kw}',
  ];
  static const _defList = [
    '.result-item',
    '.result-item .bookbox',
    'div.result-game-item',
    'table.grid tr',
    'table tr',
  ];
  static const _defTitle = [
    '.result-game-item-title a',
    'h3 a',
    '.bookbox h4 a',
    'dt a',
    'td a',
  ];
  static const _defAuthor = [
    '.result-game-item-info p',
    '.bookauthor',
    'span.s2',
    'td',
  ];
  static const _defToc = [
    '#list dd a',
    '#list dl dd a',
    'div.listmain dl dd a',
    'dl dd a',
    '.listmain dd a',
    'ul.chapter li a',
  ];
  static const _defContent = [
    '#content',
    '.content',
    'div.chapter-content',
    '#booktxt',
    '.booktxt',
    '#chaptercontent',
  ];

  List<String> _union(String ruleSel, List<String> defaults) {
    final out = <String>[..._selList(ruleSel)];
    for (final d in defaults) {
      if (!out.contains(d)) out.add(d);
    }
    return out;
  }

  String _pickList(dom.Element e, List<String> sels, String attr) {
    for (final s in sels) {
      final el = e.querySelector(s);
      if (el == null) continue;
      final v = attr.isNotEmpty
          ? (el.attributes[attr]?.trim() ?? '')
          : el.text.trim();
      if (v.isNotEmpty) return v;
    }
    return '';
  }

  @override
  Future<List<SearchResult>> search(String keyword) async {
    final templates = _union(rule.searchUrl, _defSearchTpl);
    final listSels = _union(rule.searchListSel, _defList);
    final titleSels = _union(rule.titleSel, _defTitle);
    final urlSels = _union(rule.bookUrlSel, _defTitle);
    final authorSels = _union(rule.authorSel, _defAuthor);
    final coverSels = _union(rule.coverSel, const ['img']);
    return _tryAll((base) async {
      Object? lastErr;
      for (final tpl in templates) {
        try {
          final url =
              abs(tpl.replaceAll('{kw}', Uri.encodeComponent(keyword)), base);
          final doc = _doc(await _fetch(url, referer: base));
          final out = <SearchResult>[];
          for (final sel in listSels) {
            for (final e in doc.querySelectorAll(sel)) {
              final title = _pickList(e, titleSels, '');
              final href = _pickList(e, urlSels, 'href');
              if (title.isEmpty || href.isEmpty || title.length > 80) continue;
              if (href.contains('javascript')) continue;
              final cover = _pickList(e, coverSels, rule.coverAttr);
              out.add(SearchResult(
                sourceId: id,
                bookId: abs(href, base),
                title: title,
                author: _pickList(e, authorSels, ''),
                cover: cover.isEmpty ? null : abs(cover, base),
                intro: _pick(e, rule.introSel, ''),
              ));
            }
            if (out.isNotEmpty) break;
          }
          if (out.isNotEmpty) return out;
          lastErr = Exception('未匹配到结果');
        } catch (e) {
          lastErr = e;
        }
      }
      throw lastErr ?? Exception('未匹配到结果');
    });
  }

  List<Chapter> _chapters(dom.Document doc, String base) {
    final out = <Chapter>[];
    var i = 0;
    for (final sel in _union(rule.tocListSel, _defToc)) {
      for (final e in doc.querySelectorAll(sel)) {
        final a = e.localName == 'a' ? e : e.querySelector('a');
        final h = a?.attributes['href']?.trim() ?? '';
        final t = (a?.text ?? e.text).trim();
        if (h.isEmpty || t.isEmpty) continue;
        out.add(Chapter(id: abs(h, base), title: t, index: i++));
      }
      if (out.isNotEmpty) return out;
    }
    return out;
  }

  @override
  Future<BookMeta> detail(SearchResult r) async {
    final chapters = await _tryAll((base) async {
      final url = rule.tocUrl.replaceAll('{bookUrl}', r.bookId);
      final doc = _doc(await _fetch(url, referer: base));
      final list = _chapters(doc, base);
      if (list.isEmpty) throw Exception('未匹配到目录');
      return list;
    });
    return BookMeta(
      id: '$id|${r.bookId}',
      sourceId: id,
      bookId: r.bookId,
      title: r.title,
      author: r.author,
      cover: r.cover,
      intro: r.intro,
      chapters: chapters,
      sourceName: name,
    );
  }

  @override
  Future<String> chapterContent(BookMeta book, Chapter chapter) async {
    return _tryAll((base) async {
      final url = rule.contentUrl.replaceAll('{chapterUrl}', chapter.id);
      final doc = _doc(await _fetch(url, referer: base));
      for (final sel in _union(rule.contentSel, _defContent)) {
        final el = doc.querySelector(sel);
        if (el == null) continue;
        final t = cleanChapterText(htmlToText(el.outerHtml));
        if (t.trim().length > 20) return t;
      }
      throw Exception('未找到正文（contentSel 不匹配）');
    });
  }
}

/// 内置规则源的默认模板（可被用户在设置里编辑）。
///
/// 说明：
/// - `base` 支持逗号分隔的多个域名，会按顺序自动尝试，直到某个可用；
/// - 各选择器支持 `|` 分隔的多个备选，按顺序取第一个命中；
/// - `searchUrl` 支持 `|` 分隔的多个搜索地址模板。
const List<SourceRule> defaultRules = [
  SourceRule(
    id: 'bg_1',
    name: '笔趣阁通用',
    base:
        'https://www.xbiquge.info/, https://www.52bqg.com/, https://www.xbiquge.cc/, https://www.biquge365.net/, https://www.d8zw.com/, https://www.bqg.info/, http://www.xbiquge.la/, http://www.bqg5200.com/, https://www.xbiquge.com/, https://www.qudushu.com/, https://www.aikanshu.com/',
    charset: 'utf8',
    searchUrl:
        '/search.php?keyword={kw}|/modules/article/search.php?searchkey={kw}|/search.php?searchkey={kw}|/search.html?searchtype=all&keyword={kw}|/so.php?keyword={kw}|/search?keyword={kw}',
    searchListSel:
        '.result-item|.result-item .bookbox|div.result-game-item|table.grid tr|table tr',
    titleSel: '.result-game-item-title a|h3 a|.bookbox h4 a|dt a|td a',
    authorSel: '.result-game-item-info p|.bookauthor|span.s2|td',
    coverSel: '.result-game-item-pic img|.bookbox img|img',
    coverAttr: 'src',
    bookUrlSel: '.result-game-item-title a|h3 a|.bookbox h4 a|dt a|td a',
    introSel: '.result-game-item-desc|.bookintro|span.s3',
    tocUrl: '{bookUrl}',
    tocListSel: '#list dd a|#list dl dd a|div.listmain dl dd a|dl dd a',
    chapterSel: 'a',
    contentUrl: '{chapterUrl}',
    contentSel: '#content|.content|div.chapter-content',
  ),
  SourceRule(
    id: 'bg_2',
    name: '顶点小说',
    base:
        'https://www.wxsy.net/, https://www.xtxxs9.com/, https://www.0xs.net/',
    charset: 'utf8',
    searchUrl:
        '/search.html?searchtype=all&keyword={kw}|/search.php?keyword={kw}',
    searchListSel:
        '.result-list .result-item|.result-item|div.result-game-item',
    titleSel: '.result-game-item-title a|h3 a',
    authorSel: '.result-game-item-info p|.bookauthor',
    coverSel: '.result-game-item-pic img|img',
    coverAttr: 'src',
    bookUrlSel: '.result-game-item-title a|h3 a',
    introSel: '.result-game-item-desc|.bookintro',
    tocUrl: '{bookUrl}',
    tocListSel: '#list dd a|#list dl dd a|div.listmain dl dd a',
    chapterSel: 'a',
    contentUrl: '{chapterUrl}',
    contentSel: '#content|.content|div.chapter-content',
  ),
  SourceRule(
    id: 'bg_3',
    name: '69书吧',
    base:
        'https://www.69shuba.com/, https://www.69shuba.cx/, https://www.69shu.com/',
    charset: 'utf8',
    searchUrl: '/search.php?searchkey={kw}|/search.php?keyword={kw}',
    searchListSel: '.search-list li|div.search-result li|.result-item',
    titleSel: '.s2 a|h4 a|.result-game-item-title a',
    authorSel: '.s4|.bookauthor|.result-game-item-info p',
    coverSel: 'img',
    coverAttr: 'src',
    bookUrlSel: '.s2 a|h4 a|.result-game-item-title a',
    introSel: '.s3|.bookintro',
    tocUrl: '{bookUrl}',
    tocListSel: '#list dl dd a|#list dd a|div.listmain dl dd a',
    chapterSel: 'a',
    contentUrl: '{chapterUrl}',
    contentSel: '#content|.content|div.chapter-content',
  ),
  SourceRule(
    id: 'bg_4',
    name: '新笔趣阁',
    base:
        'https://www.xbiquge.info/, https://www.xbiquge.cc/, https://www.52bqg.com/',
    charset: 'utf8',
    searchUrl: '/search.php?keyword={kw}',
    searchListSel: '.result-item|.result-item .bookbox',
    titleSel: '.result-game-item-title a|h3 a|.bookbox h4 a',
    authorSel: '.result-game-item-info p|.bookauthor',
    coverSel: '.result-game-item-pic img|img',
    coverAttr: 'src',
    bookUrlSel: '.result-game-item-title a|h3 a|.bookbox h4 a',
    introSel: '.result-game-item-desc|.bookintro',
    tocUrl: '{bookUrl}',
    tocListSel: '#list dd a|#list dl dd a|div.listmain dl dd a',
    chapterSel: 'a',
    contentUrl: '{chapterUrl}',
    contentSel: '#content|.content|div.chapter-content',
  ),
  SourceRule(
    id: 'bg_5',
    name: '全本小说',
    base:
        'https://quanben5.com/, https://www.dxmwx.org/, https://www.101kks.com/',
    charset: 'utf8',
    searchUrl: '/search.php?keyword={kw}|/search?keyword={kw}',
    searchListSel: '.result-item|.result-item .bookbox|div.result-game-item',
    titleSel: '.result-game-item-title a|h3 a|.bookbox h4 a',
    authorSel: '.result-game-item-info p|.bookauthor',
    coverSel: '.result-game-item-pic img|img',
    coverAttr: 'src',
    bookUrlSel: '.result-game-item-title a|h3 a|.bookbox h4 a',
    introSel: '.result-game-item-desc|.bookintro',
    tocUrl: '{bookUrl}',
    tocListSel: '#list dd a|#list dl dd a|div.listmain dl dd a',
    chapterSel: 'a',
    contentUrl: '{chapterUrl}',
    contentSel: '#content|.content|div.chapter-content',
  ),
  SourceRule(
    id: 'bg_6',
    name: '书海阁',
    base:
        'https://www.shuhaige.net/, https://xszj.org/, https://www.xiaoshuohu.com/',
    charset: 'utf8',
    searchUrl:
        '/search.html?searchtype=all&keyword={kw}|/search.php?keyword={kw}',
    searchListSel: '.result-list .result-item|.result-item',
    titleSel: '.result-game-item-title a|h3 a',
    authorSel: '.result-game-item-info p|.bookauthor',
    coverSel: '.result-game-item-pic img|img',
    coverAttr: 'src',
    bookUrlSel: '.result-game-item-title a|h3 a',
    introSel: '.result-game-item-desc|.bookintro',
    tocUrl: '{bookUrl}',
    tocListSel: '#list dd a|#list dl dd a|div.listmain dl dd a',
    chapterSel: 'a',
    contentUrl: '{chapterUrl}',
    contentSel: '#content|.content|div.chapter-content',
  ),
  SourceRule(
    id: 'bg_7',
    name: '香书笔尖系',
    base:
        'http://www.xbiquwk.com/, http://www.ibiqugu.net/, http://www.ujxsw.org/, http://www.99wx.info/, http://www.mcxs.la/',
    charset: 'utf8',
    searchUrl: '/search.php?keyword={kw}|/search?keyword={kw}',
    searchListSel: '.result-item|.search-list li|div.result-game-item',
    titleSel: '.result-game-item-title a|h3 a|.s2 a',
    authorSel: '.result-game-item-info p|.bookauthor|.s4',
    coverSel: '.result-game-item-pic img|img',
    coverAttr: 'src',
    bookUrlSel: '.result-game-item-title a|h3 a|.s2 a',
    introSel: '.result-game-item-desc|.bookintro',
    tocUrl: '{bookUrl}',
    tocListSel: '#list dd a|#list dl dd a|div.listmain dl dd a',
    chapterSel: 'a',
    contentUrl: '{chapterUrl}',
    contentSel: '#content|.content|div.chapter-content',
  ),
  SourceRule(
    id: 'bg_8',
    name: '少年小说网',
    base:
        'https://www.snxsw.com/, http://www.yeudusk.com/, https://www.96dushu.com/, http://www.dongtanxs.com/',
    charset: 'utf8',
    searchUrl: '/search.php?keyword={kw}|/search?keyword={kw}',
    searchListSel: '.result-item|.search-list li|div.result-game-item',
    titleSel: '.result-game-item-title a|h3 a|.s2 a',
    authorSel: '.result-game-item-info p|.bookauthor|.s4',
    coverSel: '.result-game-item-pic img|img',
    coverAttr: 'src',
    bookUrlSel: '.result-game-item-title a|h3 a|.s2 a',
    introSel: '.result-game-item-desc|.bookintro',
    tocUrl: '{bookUrl}',
    tocListSel: '#list dd a|#list dl dd a|div.listmain dl dd a',
    chapterSel: 'a',
    contentUrl: '{chapterUrl}',
    contentSel: '#content|.content|div.chapter-content',
  ),
  SourceRule(
    id: 'bg_9',
    name: '哔哩轻小说',
    base: 'https://www.linovelib.com/',
    charset: 'utf8',
    searchUrl:
        '/search.html?searchtype=all&keyword={kw}|/search.php?keyword={kw}',
    searchListSel: '.bookbox|.result-item|li',
    titleSel: 'h4 a|h3 a|.result-game-item-title a',
    authorSel: '.bookauthor|span.s2|.result-game-item-info p',
    coverSel: 'img',
    coverAttr: 'src',
    bookUrlSel: 'h4 a|h3 a|.result-game-item-title a',
    introSel: '.result-game-item-desc|.bookintro',
    tocUrl: '{bookUrl}',
    tocListSel: '#list dd a|#list dl dd a|div.listmain dl dd a',
    chapterSel: 'a',
    contentUrl: '{chapterUrl}',
    contentSel: '#content|.content|div.chapter-content',
  ),
  SourceRule(
    id: 'bg_10',
    name: '速读谷',
    base: 'https://www.suduguu.com/, https://www.hetushu.com/',
    charset: 'utf8',
    searchUrl: '/search.php?keyword={kw}|/search?keyword={kw}',
    searchListSel: '.result-item|.search-list li|div.result-game-item',
    titleSel: '.result-game-item-title a|h3 a|.s2 a',
    authorSel: '.result-game-item-info p|.bookauthor|.s4',
    coverSel: '.result-game-item-pic img|img',
    coverAttr: 'src',
    bookUrlSel: '.result-game-item-title a|h3 a|.s2 a',
    introSel: '.result-game-item-desc|.bookintro',
    tocUrl: '{bookUrl}',
    tocListSel: '#list dd a|#list dl dd a|div.listmain dl dd a',
    chapterSel: 'a',
    contentUrl: '{chapterUrl}',
    contentSel: '#content|.content|div.chapter-content',
  ),
];

RuleSource ruleSourceOf(SourceRule r) => RuleSource(r);

String ruleToJson(SourceRule r) => jsonEncode(r.toJson());
SourceRule ruleFromJson(String s) =>
    SourceRule.fromJson(jsonDecode(s) as Map<String, dynamic>);
