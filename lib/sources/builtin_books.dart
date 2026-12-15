import 'package:flutter/services.dart' show rootBundle;

import '../models/book.dart';
import '../sources/local_import.dart';

/// 内置的公版书籍（来源于「中華經典古籍精校」开源项目，公有领域）。
/// 这些书不依赖任何在线站点，安装后立即可读、可搜。
class BuiltinBook {
  final String asset;
  final String id;
  final String title;
  final String author;
  final String intro;

  const BuiltinBook({
    required this.asset,
    required this.id,
    required this.title,
    required this.author,
    required this.intro,
  });
}

const List<BuiltinBook> builtinBooks = [
  BuiltinBook(
    asset: 'assets/books/xiyouji.txt',
    id: 'builtin_xiyouji',
    title: '西游记',
    author: '吴承恩',
    intro: '西遊記 〔明〕吳承恩 著 · 一百回足本',
  ),
  BuiltinBook(
    asset: 'assets/books/sanguoyanyi.txt',
    id: 'builtin_sanguo',
    title: '三国演义',
    author: '罗贯中',
    intro: '三國演義 〔明〕羅貫中 著 · 一百二十回足本',
  ),
  BuiltinBook(
    asset: 'assets/books/shishuoxinyu.txt',
    id: 'builtin_shishuo',
    title: '世说新语',
    author: '刘义庆',
    intro: '世說新語 〔南朝宋〕劉義慶 撰 · 三十六门',
  ),
];

/// 从 assets 解析章节并写入本地书库，返回可直接放入书架的 BookMeta 列表。
///
/// 公版文本的章节以 `## 第X回 …` 标记，正好对应阅读器的章节结构。
Future<List<BookMeta>> loadBuiltinBooks(LocalLibrary library) async {
  final out = <BookMeta>[];
  for (final spec in builtinBooks) {
    final raw = await rootBundle.loadString(spec.asset);
    final parts = raw.split(RegExp(r'^##\s+', multiLine: true));
    final chapters = <(String, String)>[];
    // parts[0] 是文件头注释，parts[1] 是书名行，其后才是章节。
    for (var i = 2; i < parts.length; i++) {
      final chunk = parts[i];
      final nl = chunk.indexOf('\n');
      final title = (nl < 0 ? chunk : chunk.substring(0, nl)).trim();
      final body = (nl < 0 ? '' : chunk.substring(nl + 1)).trim();
      if (body.isEmpty) continue;
      chapters.add((title, body));
    }
    if (chapters.isEmpty) continue;

    final dir = await library.importText(
      dirName: spec.id,
      title: spec.title,
      author: spec.author,
      chapters: chapters,
    );
    out.add(BookMeta(
      id: 'local|${spec.id}',
      sourceId: 'local',
      bookId: spec.title,
      title: spec.title,
      author: spec.author,
      intro: spec.intro,
      isLocal: true,
      localBookDir: dir,
      chapters: [
        for (var i = 0; i < chapters.length; i++)
          Chapter(id: '$i', title: chapters[i].$1, index: i)
      ],
      sourceName: '内置书库',
    ));
  }
  return out;
}
