import 'package:html/parser.dart' as parser;

import '../core/utils.dart';
import '../models/book.dart';
import '../models/source.dart';
import 'local_import.dart';

/// 爱下电子书（aixdzs.com）：下载站源，搜索 → 详情 → 整本下载 → 导入本地。
/// 站点结构可能调整，此处按常见模板实现，失败时提示用户换源或改规则。
class AixdzsSource extends BookSource {
  final String base;

  AixdzsSource({this.base = 'https://www.aixdzs.com/'});

  @override
  String get id => 'aixdzs';
  @override
  String get name => '爱下电子书';
  @override
  String get description => '下载站 · 整本校对 txt/epub 导入本地';
  @override
  SourceKind get kind => SourceKind.webNovel;
  @override
  String? get homepage => base;
  @override
  bool get supportsFullDownload => true;

  String abs(String u) => resolveUrl(base, u);

  @override
  Future<List<SearchResult>> search(String keyword) async {
    final url = abs('/search?keyword=${Uri.encodeComponent(keyword)}');
    final html = await fetchHtml(url, referer: base);
    final doc = parser.parse(html);
    final out = <SearchResult>[];
    for (final a in doc.querySelectorAll('a[href*="book"], a[href*="novel"]')) {
      final href = a.attributes['href']?.trim() ?? '';
      final title = a.text.trim();
      if (title.isEmpty || title.length > 60 || href.contains('javascript'))
        continue;
      if (!RegExp(r'(book|novel)/[\d]+').hasMatch(href)) continue;
      out.add(SearchResult(
          sourceId: id, bookId: abs(href), title: title, author: ''));
    }
    if (out.isEmpty) throw Exception('爱下电子书未返回结果（站点结构可能已调整）');
    // 去重
    final seen = <String>{};
    return out.where((r) => seen.add(r.bookId)).toList();
  }

  @override
  Future<BookMeta> detail(SearchResult r) async {
    final html = await fetchHtml(r.bookId, referer: base);
    final doc = parser.parse(html);
    String pick(String sel) => (doc.querySelector(sel)?.text ?? '').trim();
    final cover =
        doc.querySelector('.pic img, .cover img, img.cover')?.attributes['src'];
    return BookMeta(
      id: '$id|${r.bookId}',
      sourceId: id,
      bookId: r.bookId,
      title: pick('h1').isEmpty ? r.title : pick('h1'),
      author: pick('.info p, .author, p.author'),
      cover: cover == null || cover.isEmpty ? r.cover : abs(cover),
      intro: pick('.intro, #intro, .desc'),
      chapters: const [Chapter(id: '0', title: '整本下载', index: 0)],
      sourceName: name,
    );
  }

  @override
  Future<String> chapterContent(BookMeta book, Chapter chapter) async {
    return downloadText(SearchResult(
      sourceId: id,
      bookId: book.bookId,
      title: book.title,
      author: book.author,
    ));
  }

  @override
  Future<String> downloadText(SearchResult r) async {
    final html = await fetchHtml(r.bookId, referer: base);
    final doc = parser.parse(html);
    String? fileUrl;
    // 1) 找下载页或直接文件链接
    for (final a in doc.querySelectorAll('a[href]')) {
      final href = a.attributes['href']?.trim() ?? '';
      if (href.isEmpty || href.contains('javascript')) continue;
      if (RegExp(r'\.(txt|epub)$', caseSensitive: false).hasMatch(href)) {
        fileUrl = abs(href);
        break;
      }
      if (href.contains('download') || href.contains('down')) {
        fileUrl = abs(href);
      }
    }
    if (fileUrl == null) throw Exception('未找到下载链接（站点结构可能已调整）');

    // 2) 若为下载页，则解析真实文件链接
    if (!RegExp(r'\.(txt|epub)$', caseSensitive: false).hasMatch(fileUrl)) {
      final page = await fetchHtml(fileUrl, referer: base);
      final d2 = parser.parse(page);
      for (final a in d2.querySelectorAll('a[href]')) {
        final href = a.attributes['href']?.trim() ?? '';
        if (RegExp(r'\.(txt|epub)$', caseSensitive: false).hasMatch(href)) {
          fileUrl = abs(href);
          break;
        }
      }
    }

    // 3) 下载并解码
    final target = fileUrl;
    if (target == null) throw Exception('未找到有效下载链接');
    final bytes = await fetchBytes(target, referer: base);
    final isEpub = target.toLowerCase().endsWith('.epub');
    if (isEpub) {
      final chapters = LocalLibrary.parseEpubBytes(bytes);
      return chapters.map((c) => '${c.$1}\n\n${c.$2}').join('\n\n');
    }
    return decodeLocalText(bytes);
  }
}
