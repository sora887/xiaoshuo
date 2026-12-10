import 'dart:convert';
import 'dart:typed_data';

import 'package:fast_gbk/fast_gbk.dart';
import 'package:http/http.dart' as http;

import 'webview_fetch.dart';

const String _ua =
    'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Mobile Safari/537.36';

/// 智能抓取：先走 HTTP；被 Cloudflare / 403 拦截时自动改用 WebView（真实浏览器内核）。
///
/// 这是同类阅读器（Legado「浏览器探测」）对付 5 秒盾 / JS Challenge 的标准做法：
/// 纯 HTTP 永远拿不到 cf_clearance，只有浏览器内核能通过验证。
Future<String> fetchHtmlSmart(
  String url, {
  String charset = 'utf8',
  String? referer,
  Duration timeout = const Duration(seconds: 8),
}) async {
  final wv = WebViewFetcher.instance;

  // 该域名已知需要 WebView：直接走浏览器，省掉一次必败的 HTTP。
  if (!wv.needsWebView(url)) {
    try {
      final html = await fetchHtml(url,
          charset: charset, referer: referer, timeout: timeout);
      if (!looksLikeChallenge(html)) return html;
    } catch (e) {
      final t = e.toString();
      final blocked = t.contains('HTTP 403') || t.contains('HTTP 503');
      if (!blocked) rethrow; // 超时/404/连接失败交给上层按域名轮试
    }
  }

  final html = await wv.fetch(url);
  if (html != null && html.trim().isNotEmpty) return html;
  throw Exception('被 Cloudflare/人机验证拦截，浏览器内核也未通过');
}

/// 拉取网页并解码。charset 支持 'utf8' / 'gbk'；自动兜底。
Future<String> fetchHtml(
  String url, {
  String charset = 'utf8',
  String? referer,
  Map<String, String>? headers,
  Duration timeout = const Duration(seconds: 20),
}) async {
  final uri = Uri.parse(url);
  final resp = await http.get(
    uri,
    headers: {
      'User-Agent': _ua,
      'Accept':
          'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.8,ja;q=0.7',
      if (referer != null) 'Referer': referer,
      ...?headers,
    },
  ).timeout(timeout);

  if (resp.statusCode != 200) {
    throw Exception('请求失败（HTTP ${resp.statusCode}）');
  }
  final bytes = resp.bodyBytes;
  final ct = resp.headers['content-type'] ?? '';
  String decoded;
  if (charset == 'gbk' ||
      ct.toLowerCase().contains('gbk') ||
      ct.toLowerCase().contains('gb2312')) {
    decoded = _gbk(bytes);
    if (decoded.contains('\uFFFD')) decoded = _gbk(bytes); // 已被替代字符则重试一次
  } else {
    decoded = utf8.decode(bytes, allowMalformed: true);
    // UTF-8 严格校验失败且疑似 GBK 时兜底。
    if (decoded.contains('\uFFFD') && _looksGbk(bytes)) decoded = _gbk(bytes);
  }
  return decoded;
}

String _gbk(Uint8List bytes) {
  try {
    return gbk.decode(bytes, allowMalformed: true);
  } catch (_) {
    return String.fromCharCodes(bytes);
  }
}

bool _looksGbk(Uint8List bytes) {
  // 简单启发：大量 0x80-0xFF 高位字节连续成对，符合 GBK 双字节特征。
  if (bytes.length < 8) return false;
  var high = 0;
  for (final b in bytes) {
    if (b >= 0x80) high++;
  }
  return high * 2 >= bytes.length * 2 ~/ 3; // 高位字节占比较大
}

/// GBK 编码（用于 GBK 站点的搜索参数）。
String gbkEncode(String s) {
  final bytes = gbk.encode(s);
  return bytes
      .map((b) => '%${b.toRadixString(16).padLeft(2, '0').toUpperCase()}')
      .join();
}

/// 拉取二进制内容（用于下载整本 txt/epub）。
Future<List<int>> fetchBytes(String url, {String? referer}) async {
  final uri = Uri.parse(url);
  final resp = await http.get(uri, headers: {
    'User-Agent': _ua,
    if (referer != null) 'Referer': referer
  }).timeout(const Duration(seconds: 30));
  if (resp.statusCode != 200) throw Exception('下载失败（HTTP ${resp.statusCode}）');
  return resp.bodyBytes;
}

String resolveUrl(String base, String u) {
  final uri = Uri.tryParse(u);
  if (uri == null) return u;
  if (uri.hasScheme) return uri.toString();
  final b = Uri.tryParse(base);
  if (b == null) return u;
  return b.resolveUri(uri).toString();
}

/// 清洗章节正文：去掉多余空白、站名水印、常见推广段落。
String cleanChapterText(String raw) {
  var t = raw;
  t = t
      .replaceAll('\u00A0', ' ')
      .replaceAll('\u3000', ' ')
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n');
  // 常见盗版水印与广告。
  final ads = RegExp(
    r'((?:天才一秒记住|一秒记住|笔趣阁|顶点小说|69书吧|请记住本站|本站网址|最新章节请访问|手机用户请浏览|新笔趣阁|最快更新)[^\n]{0,40}(?:址|com|la|cc|net)?)',
    caseSensitive: false,
  );
  t = t.replaceAll(ads, '');
  final lines =
      t.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  return lines.join('\n\n');
}

final RegExp _chapterHead = RegExp(
  r'^\s*(?:第\s*[0-9零一二三四五六七八九十百千万两]+\s*[章卷节集回话篇部]|'
  r'[0-9]{1,6}[.、\s]+|[零一二三四五六七八九十百千万两]+[、\s]+|'
  r'序章|序言|楔子|番外|后记|尾声|引子|终章|外传|Chapter\s*\d+|'
  r'第[0-9零一二三四五六七八九十百千万两]+[章卷节回话]\s*[^。！？]*)\s*$',
);

/// 把本地 txt 按章节标题切分。无标题时按长度切块。
List<(String, String)> splitLocalChapters(String fullText) {
  final lines = fullText.split('\n');
  final chapters = <(String, String)>[];
  final buf = StringBuffer();
  String? curTitle;

  void flush() {
    final content = buf.toString().trim();
    if (content.isNotEmpty || (curTitle != null && curTitle!.isNotEmpty)) {
      chapters.add((curTitle ?? '', content));
    }
    buf.clear();
    curTitle = null;
  }

  for (final raw in lines) {
    final line = raw.trim();
    if (line.length <= 40 && _chapterHead.hasMatch(line)) {
      flush();
      curTitle = line;
    } else {
      if (line.isNotEmpty) buf.writeln(line);
    }
  }
  flush();

  if (chapters.isEmpty) {
    // 无任何标题：按 2000 字左右切块。
    var body = fullText.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
    if (body.isEmpty) return chapters;
    final total = body.length;
    const block = 2400;
    var i = 0;
    var n = 0;
    while (i < total) {
      final end = (i + block) < total ? i + block : total;
      chapters.add(('第${++n}段', body.substring(i, end).trim()));
      i = end;
    }
  }
  return chapters;
}

/// 简单 HTML 转纯文本（本地 html 用）。
String htmlToText(String html) => html
    .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
    .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n')
    .replaceAll(RegExp(r'<[^>]+>'), '')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"');

/// 从字节流解码文本：优先 UTF-8（含 BOM），失败回退 GBK。
String decodeLocalText(List<int> bytes) {
  if (bytes.length >= 3 &&
      bytes[0] == 0xEF &&
      bytes[1] == 0xBB &&
      bytes[2] == 0xBF) {
    return utf8.decode(bytes.sublist(3), allowMalformed: true);
  }
  if (bytes.length >= 2 &&
      ((bytes[0] == 0xFF && bytes[1] == 0xFE) ||
          (bytes[0] == 0xFE && bytes[1] == 0xFF))) {
    return _decodeUtf16(bytes);
  }
  final u8 = utf8.decode(bytes, allowMalformed: true);
  if (!u8.contains('\uFFFD')) return u8;
  return _gbk(Uint8List.fromList(bytes));
}

String _decodeUtf16(List<int> bytes) {
  final le = bytes[0] == 0xFF;
  final u8 = <int>[];
  for (var i = 2; i + 1 < bytes.length; i += 2) {
    final c =
        le ? bytes[i] | (bytes[i + 1] << 8) : (bytes[i] << 8) | bytes[i + 1];
    u8.add(c);
  }
  try {
    return utf8.decode(String.fromCharCodes(u8).codeUnits,
        allowMalformed: true);
  } catch (_) {
    return String.fromCharCodes(u8);
  }
}
