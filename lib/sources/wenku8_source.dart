import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as parser;

import '../core/utils.dart';
import '../models/book.dart';
import '../models/source.dart';

/// 轻小说文库（wenku8）源。
/// 站点可能因维护/关停而不可用，故所有请求都会明确报错，便于用户换源。
class Wenku8Source extends BookSource {
  static const String _base = 'https://wenku8.net/';

  @override
  String get id => 'wenku8';
  @override
  String get name => '轻小说文库';
  @override
  String get description => '日本轻小说（GBK 网页源，站点维护中可能不可用）';
  @override
  SourceKind get kind => SourceKind.lightNovel;
  @override
  String? get homepage => _base;

  /// 实测 onebook.php 已返回「本站正式关闭」公告，不再参与自动搜索。
  @override
  bool get isAvailable => false;

  dom.Document _doc(String html) => parser.parse(html);

  @override
  Future<List<SearchResult>> search(String keyword) async {
    final q = gbkEncode(keyword);
    final url = '$_base modules.php?mod=article&searchtype=title&searchkey=$q'
        .replaceAll(' ', '');
    final html = await fetchHtml(url, charset: 'gbk', referer: _base);
    if (html.contains('Just a moment') || html.contains('cf_chl')) {
      throw Exception('轻小说文库触发了人机验证，请稍后重试或换源');
    }
    final doc = _doc(html);
    final out = <SearchResult>[];
    for (final a in doc.querySelectorAll('a[href*="mod=article"]')) {
      final href = a.attributes['href'] ?? '';
      final m = RegExp(r'aid=(\d+)').firstMatch(href);
      if (m == null) continue;
      final title = a.text.trim();
      if (title.isEmpty || title.length > 60) continue;
      final row = a.parent?.parent; // 结果行容器
      out.add(SearchResult(
        sourceId: id,
        bookId: m.group(1)!,
        title: title,
        author: row?.text.replaceAll(title, '').trim() ?? '',
        cover: null,
      ));
    }
    if (out.isEmpty) {
      throw Exception('轻小说文库未返回结果（站点可能不可用），请换源');
    }
    // 去重（列表页常含顶部导航同名链接）。
    final seen = <String>{};
    return out.where((r) => seen.add(r.bookId)).toList();
  }

  @override
  Future<BookMeta> detail(SearchResult r) async {
    final catalog = await fetchHtml(
      '$_base modules.php?mod=article&aid=${r.bookId}'.replaceAll(' ', ''),
      charset: 'gbk',
      referer: _base,
    );
    final doc = _doc(catalog);
    final chapters = <Chapter>[];
    var i = 0;
    for (final a in doc.querySelectorAll('a[href*="onebook.php"]')) {
      final href = a.attributes['href'] ?? '';
      final m = RegExp(r'vid=(\d+)').firstMatch(href);
      if (m == null) continue;
      final t = a.text.trim();
      if (t.isEmpty) continue;
      chapters.add(Chapter(id: m.group(1)!, title: t, index: i++));
    }
    final title =
        doc.querySelector('h1, #title, .title')?.text.trim() ?? r.title;
    return BookMeta(
      id: '$id|${r.bookId}',
      sourceId: id,
      bookId: r.bookId,
      title: title.isEmpty ? r.title : title,
      author: r.author,
      cover: r.cover,
      intro: r.intro,
      chapters: chapters,
      sourceName: name,
    );
  }

  @override
  Future<String> chapterContent(BookMeta book, Chapter chapter) async {
    final html = await fetchHtml(
      '$_base onebook.php?vid=${chapter.id}'.replaceAll(' ', ''),
      charset: 'gbk',
      referer: _base,
    );
    final doc = _doc(html);
    final el = doc.querySelector('#content');
    if (el == null) throw Exception('未找到正文内容');
    final text = cleanChapterText(htmlToText(el.outerHtml));
    if (text.isEmpty || text.contains('本站正式关闭')) {
      throw Exception('该章节已下线或站点关闭');
    }
    return text;
  }
}
