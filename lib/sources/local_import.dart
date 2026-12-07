import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:path_provider/path_provider.dart';

import '../core/utils.dart';
import '../models/book.dart';

/// 本地书籍导入与解析（txt / epub）。
class LocalLibrary {
  Future<Directory> _root() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/local_books');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// 导入本地文件，返回解析后的 BookMeta。
  Future<BookMeta> import(String filePath) async {
    final f = File(filePath);
    if (!await f.exists()) throw Exception('文件不存在');
    final name = f.uri.pathSegments.last;
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    if (ext != 'txt' && ext != 'epub') {
      throw Exception('暂只支持 .txt / .epub（收到 .$ext）');
    }
    final root = await _root();
    final dirName =
        '${DateTime.now().millisecondsSinceEpoch}_${name.hashCode.abs()}';
    final dir = Directory('${root.path}/$dirName');
    await dir.create(recursive: true);

    List<(String, String)> chapters;
    if (ext == 'txt') {
      final bytes = await f.readAsBytes();
      chapters = splitLocalChapters(decodeLocalText(bytes));
    } else {
      chapters = _parseEpub(await f.readAsBytes());
    }
    if (chapters.isEmpty) throw Exception('未能从文件中解析出内容');

    final chapterList = <Chapter>[];
    for (var i = 0; i < chapters.length; i++) {
      chapterList.add(Chapter(id: '$i', title: chapters[i].$1, index: i));
    }
    await File('${dir.path}/chapters.json').writeAsString(
      jsonEncode([
        for (final c in chapters) {'t': c.$1, 'c': c.$2}
      ]),
      flush: true,
    );

    return BookMeta(
      id: 'local|$dirName',
      sourceId: 'local',
      bookId: name,
      title:
          name.replaceAll(RegExp(r'\.(txt|epub)$', caseSensitive: false), ''),
      author: '本地书籍',
      isLocal: true,
      localPath: filePath,
      localBookDir: dir.path,
      chapters: chapterList,
      sourceName: '本地',
    );
  }

  Future<String> chapterContent(BookMeta book, Chapter ch) async {
    final f = File('${book.localBookDir}/chapters.json');
    if (!await f.exists()) throw Exception('本地章节数据丢失');
    final list = (jsonDecode(await f.readAsString()) as List).cast<Map>();
    final idx = ch.index;
    if (idx < 0 || idx >= list.length) throw Exception('章节不存在');
    return list[idx]['c'] as String? ?? '';
  }

  /// 将已解析的章节写入本地库（供“下载整本”源复用），返回书籍目录。
  Future<String> importText({
    required String dirName,
    required String title,
    required String author,
    required List<(String, String)> chapters,
  }) async {
    final root = await _root();
    final dir = Directory('${root.path}/$dirName');
    await dir.create(recursive: true);
    await File('${dir.path}/chapters.json').writeAsString(
      jsonEncode([
        for (final c in chapters) {'t': c.$1, 'c': c.$2}
      ]),
      flush: true,
    );
    return dir.path;
  }

  /// 解析 EPUB 字节流为章节列表（公开，供下载源复用）。
  static List<(String, String)> parseEpubBytes(List<int> bytes) =>
      _parseEpub(bytes);

  static List<(String, String)> _parseEpub(List<int> bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    String? opfPath;
    for (final f in archive) {
      if (f.name == 'META-INF/container.xml') {
        final xml = utf8.decode(f.content as List<int>);
        final m = RegExp(r'full-path="([^"]+)"').firstMatch(xml);
        opfPath = m?.group(1);
        break;
      }
    }
    if (opfPath == null) throw Exception('EPUB 结构异常（缺少 container.xml）');

    ArchiveFile? find(String name) {
      for (final f in archive) {
        if (f.name == name) return f;
      }
      return null;
    }

    final opf = utf8.decode(find(opfPath)!.content as List<int>);
    final base = opfPath.contains('/')
        ? opfPath.substring(0, opfPath.lastIndexOf('/') + 1)
        : '';

    // manifest: id -> href
    final manifest = <String, String>{};
    for (final m in RegExp(r'<item[^>]*>').allMatches(opf)) {
      final tag = m.group(0)!;
      final id = RegExp(r'id="([^"]+)"').firstMatch(tag)?.group(1);
      final href = RegExp(r'href="([^"]+)"').firstMatch(tag)?.group(1);
      if (id != null && href != null) manifest[id] = href;
    }
    // spine 顺序
    final spine = <String>[];
    for (final m in RegExp(r'<itemref[^>]*>').allMatches(opf)) {
      final idref =
          RegExp(r'idref="([^"]+)"').firstMatch(m.group(0)!)?.group(1);
      if (idref != null) spine.add(idref);
    }

    final chapters = <(String, String)>[];
    var i = 0;
    for (final idref in spine) {
      final href = manifest[idref];
      if (href == null) continue;
      final path = (base + href).replaceAll('//', '/');
      final file = find(path) ?? find(_decodeHref(href));
      if (file == null) continue;
      final html =
          utf8.decode((file.content as List<int>), allowMalformed: true);
      final title = RegExp(r'<title[^>]*>([^<]*)</title>', caseSensitive: false)
          .firstMatch(html)
          ?.group(1)
          ?.trim();
      final text = htmlToText(html);
      if (text.trim().isEmpty) continue;
      chapters
          .add((title?.isNotEmpty == true ? title! : '第${++i}章', text.trim()));
    }
    if (chapters.isEmpty) throw Exception('EPUB 未解析出正文（可能为图片版或加密版）');
    return chapters;
  }

  static String _decodeHref(String href) => Uri.decodeFull(href);
}
