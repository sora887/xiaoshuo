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

String _pick(dom.Element e, String sel, String attr) {
  if (sel.isEmpty) return '';
  if (attr.isNotEmpty) {
    final el = e.querySelector(sel);
    return el?.attributes[attr]?.trim() ?? '';
  }
  final el = e.querySelector(sel);
  return el?.text.trim() ?? '';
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
  String get description => '规则源 · ${rule.base}';
  @override
  SourceKind get kind => SourceKind.custom;
  @override
  String? get homepage => rule.base;

  String abs(String u) => resolveUrl(rule.base, u);

  Future<String> _fetch(String url, {String? referer}) async {
    final html = await fetchHtml(url, charset: rule.charset, referer: referer ?? rule.base);
    if (html.isEmpty) throw Exception('源 $name 返回空内容');
    return html;
  }

  dom.Document _doc(String html) => parser.parse(html);

  @override
  Future<List<SearchResult>> search(String keyword) async {
    final url = abs(rule.searchUrl.replaceAll('{kw}', Uri.encodeComponent(keyword)));
    final doc = _doc(await _fetch(url));
    final out = <SearchResult>[];
    for (final e in doc.querySelectorAll(rule.searchListSel)) {
      final title = _pick(e, rule.titleSel, '');
      final href = _pick(e, rule.bookUrlSel, 'href');
      if (title.isEmpty || href.isEmpty) continue;
      out.add(SearchResult(
        sourceId: id,
        bookId: abs(href),
        title: title,
        author: _pick(e, rule.authorSel, ''),
        cover: _pick(e, rule.coverSel, rule.coverAttr).isEmpty
            ? null
            : abs(_pick(e, rule.coverSel, rule.coverAttr)),
        intro: _pick(e, rule.introSel, ''),
      ));
    }
    if (out.isEmpty) throw Exception('源 $name 未匹配到结果（可能需要调整规则或换源）');
    return out;
  }

  @override
  Future<BookMeta> detail(SearchResult r) async {
    final url = rule.tocUrl.replaceAll('{bookUrl}', r.bookId);
    final doc = _doc(await _fetch(url, referer: rule.base));
    final chapters = <Chapter>[];
    var i = 0;
    for (final a in doc.querySelectorAll(rule.tocListSel)) {
      final t = a.text.trim();
      final h = a.attributes['href']?.trim() ?? '';
      if (t.isEmpty || h.isEmpty) continue;
      chapters.add(Chapter(id: abs(h), title: t, index: i++));
    }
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
    final url = rule.contentUrl.replaceAll('{chapterUrl}', chapter.id);
    final doc = _doc(await _fetch(url, referer: rule.base));
    final el = doc.querySelector(rule.contentSel);
    if (el == null) throw Exception('未找到正文（contentSel 不匹配）');
    return cleanChapterText(htmlToText(el.outerHtml));
  }
}

/// 内置规则源的默认模板（可被用户在设置里编辑）。
const List<SourceRule> defaultRules = [
  SourceRule(
    id: 'bg_1',
    name: '笔趣阁 · 通用模板',
    base: 'https://www.xbiquge.la/',
    charset: 'utf8',
    searchUrl: '/search.php?keyword={kw}',
    searchListSel: '.result-item',
    titleSel: '.result-game-item-title a',
    authorSel: '.result-game-item-info p',
    coverSel: '',
    coverAttr: 'src',
    bookUrlSel: '.result-game-item-title a',
    introSel: '.result-game-item-desc',
    tocUrl: '{bookUrl}',
    tocListSel: '#list dd a',
    chapterSel: 'a',
    contentUrl: '{chapterUrl}',
    contentSel: '#content',
  ),
  SourceRule(
    id: 'bg_2',
    name: '顶点小说 · 通用模板',
    base: 'https://www.x23us.cc/',
    charset: 'utf8',
    searchUrl: '/search.html?searchtype=all&keyword={kw}',
    searchListSel: '.result-list .result-item',
    titleSel: '.result-game-item-title a',
    authorSel: '.result-game-item-info p',
    coverSel: '',
    coverAttr: 'src',
    bookUrlSel: '.result-game-item-title a',
    introSel: '.result-game-item-desc',
    tocUrl: '{bookUrl}',
    tocListSel: '#list dd a',
    chapterSel: 'a',
    contentUrl: '{chapterUrl}',
    contentSel: '#content',
  ),
  SourceRule(
    id: 'bg_3',
    name: '69书吧 · 通用模板',
    base: 'https://www.69shu.com/',
    charset: 'utf8',
    searchUrl: '/search.php?searchkey={kw}',
    searchListSel: '.search-list li',
    titleSel: '.s2 a',
    authorSel: '.s4',
    coverSel: '',
    coverAttr: 'src',
    bookUrlSel: '.s2 a',
    introSel: '.s3',
    tocUrl: '{bookUrl}',
    tocListSel: '#list dl dd a',
    chapterSel: 'a',
    contentUrl: '{chapterUrl}',
    contentSel: '#content',
  ),
];

RuleSource ruleSourceOf(SourceRule r) => RuleSource(r);

String ruleToJson(SourceRule r) => jsonEncode(r.toJson());
SourceRule ruleFromJson(String s) =>
    SourceRule.fromJson(jsonDecode(s) as Map<String, dynamic>);
