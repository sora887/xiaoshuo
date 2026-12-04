// 校验：把真实的源读书源 JSON 转换成 App 的规则源。
// 用法：dart run tool/legado_check.dart <书源.json>
import 'dart:io';

import 'package:xingqiong_wenku/sources/legado_import.dart';

void main(List<String> args) {
  if (args.isEmpty) {
    stdout.writeln('用法: dart run tool/legado_check.dart <file.json>');
    exit(1);
  }
  final text = File(args.first).readAsStringSync();
  final res = parseLegadoJson(text);
  stdout.writeln('解析出 ${res.rules.length} 个可用书源，跳过 ${res.skipped.length} 个\n');
  if (res.skipped.isNotEmpty) {
    stdout.writeln('跳过明细：');
    for (final s in res.skipped) {
      stdout.writeln('   ✗ $s');
    }
    stdout.writeln('');
  }
  for (final r in res.rules) {
    stdout.writeln('── ${r.name}  [${r.id}]');
    stdout.writeln('   base   : ${r.base}');
    stdout.writeln('   charset: ${r.charset}');
    stdout.writeln('   search : ${r.searchUrl}');
    stdout.writeln('   list   : ${r.searchListSel}');
    stdout.writeln('   title  : ${r.titleSel}');
    stdout.writeln('   author : ${r.authorSel}');
    stdout.writeln('   bookUrl: ${r.bookUrlSel}');
    stdout.writeln('   cover  : ${r.coverSel} @${r.coverAttr}');
    stdout.writeln('   toc    : ${r.tocUrl}  list=${r.tocListSel}');
    stdout.writeln('   content: ${r.contentUrl}  sel=${r.contentSel}');
  }
}
