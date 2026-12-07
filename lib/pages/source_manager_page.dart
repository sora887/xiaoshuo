import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/app_theme.dart';
import '../core/utils.dart';
import '../models/source.dart';
import '../sources/legado_import.dart';
import '../widgets/common.dart';

class SourceManagerPage extends StatelessWidget {
  const SourceManagerPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = state.theme;
    final sources = state.allSources();
    return Scaffold(
      backgroundColor: theme.scaffoldBg,
      body: GridBackdrop(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
            children: [
              Row(
                children: [
                  IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.arrow_back_rounded, color: theme.ink)),
                  Text('书源管理',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: theme.ink)),
                  const Spacer(),
                  IconButton(
                    tooltip: '导入书源 JSON',
                    onPressed: () => _importJson(context, state),
                    icon: Icon(Icons.file_download_outlined, color: theme.ink),
                  ),
                  TextButton.icon(
                    onPressed: () => _addRule(context, state),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('新增规则源'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text('在线书源普遍存在反爬与域名更换，若某个源失效，可关闭它或编辑其域名/规则。',
                  style:
                      TextStyle(fontSize: 12, color: theme.sub, height: 1.5)),
              const SizedBox(height: 16),
              for (final s in sources)
                _SourceRow(
                  source: s,
                  enabled: state.isSourceEnabled(s),
                  onToggle: (v) => state.setSourceEnabled(s.id, v),
                  onTest: () => _test(context, state, s),
                  onEdit: s is RuleSource
                      ? () => _editRule(context, state, s.rule)
                      : null,
                  onDelete: s is RuleSource &&
                          state.customRules.any((r) => r.id == s.id)
                      ? () => state.deleteRule(s.id)
                      : null,
                ),
              const SizedBox(height: 24),
              const EmptyBooks(message: '点右上角导入书源 JSON / 新增规则源'),
              const SizedBox(height: 16),
              Text('书源市场（复制链接 → 右上角「从网址导入」）：',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.sub)),
              const SizedBox(height: 6),
              const SelectableText(
                'https://www.yckceo.com/yuedu/shuyuan\n'
                'https://shuyuan.yiove.com/complex\n'
                'https://yuedu.xiu2.xyz',
                style: TextStyle(fontSize: 12, height: 1.5),
              ),
              const SizedBox(height: 10),
              Text(
                  '同类阅读器（源阅读/阅读）都靠社区维护的书源生存：'
                  '站点会挂，书源跟着换。内置源只是初始模板，失效属正常，导入新源即可。',
                  style:
                      TextStyle(fontSize: 11.5, color: theme.sub, height: 1.5)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _test(BuildContext context, AppState state, BookSource s) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(content: Text('正在测试「${s.name}」…')));
    try {
      final results = await s.search('斗破苍穹');
      if (!context.mounted) return;
      messenger.showSnackBar(
          SnackBar(content: Text('「${s.name}」正常，搜到 ${results.length} 条结果')));
    } catch (e) {
      if (!context.mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('「${s.name}」不可用：$e')));
    }
  }

  Future<void> _importJson(BuildContext context, AppState state) async {
    final messenger = ScaffoldMessenger.of(context);
    final theme = state.theme;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: BoxDecoration(
          color: theme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                      color: theme.line,
                      borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 14),
              ListTile(
                leading: const Icon(Icons.folder_open_rounded),
                title: const Text('从文件导入 .json'),
                subtitle: const Text('源阅读 / 阅读 导出的书源文件'),
                onTap: () => Navigator.pop(context, 'file'),
              ),
              ListTile(
                leading: const Icon(Icons.content_paste_rounded),
                title: const Text('粘贴 JSON 文本'),
                subtitle: const Text('直接粘贴书源内容'),
                onTap: () => Navigator.pop(context, 'text'),
              ),
              ListTile(
                leading: const Icon(Icons.link_rounded),
                title: const Text('从网址导入'),
                subtitle: const Text('粘贴书源分享链接（网络导入）'),
                onTap: () => Navigator.pop(context, 'url'),
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !context.mounted) return;

    String? text;
    if (choice == 'file') {
      try {
        final res = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['json'],
        );
        if (res == null || res.files.isEmpty || res.files.first.path == null)
          return;
        text = await File(res.files.first.path!).readAsString();
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text('选择文件失败：$e')));
        return;
      }
    } else if (choice == 'url') {
      final url = await _urlDialog(context);
      if (url == null || url.trim().isEmpty) return;
      try {
        text = await fetchHtml(url.trim());
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text('下载书源失败：$e')));
        return;
      }
    } else {
      text = await _pasteDialog(context);
      if (text == null || text.trim().isEmpty) return;
    }

    try {
      final res = parseLegadoJson(text);
      final n = state.importRules(res.rules);
      final msg = '已导入 $n 个书源'
          '${res.skipped.isEmpty ? "" : "，跳过 ${res.skipped.length} 个（依赖 JS 规则，不支持）"}';
      messenger.showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('导入失败：$e')));
    }
  }

  Future<String?> _urlDialog(BuildContext context) async {
    final ctl = TextEditingController();
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('从网址导入书源'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: ctl,
              keyboardType: TextInputType.url,
              decoration:
                  const InputDecoration(hintText: 'https://…/shuyuan.json'),
            ),
            const SizedBox(height: 10),
            const SelectableText(
              '书源市场（复制链接粘贴到上面）：\nhttps://www.yckceo.com/yuedu/shuyuan\nhttps://shuyuan.yiove.com/complex\nhttps://yuedu.xiu2.xyz',
              style: TextStyle(fontSize: 11.5),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, ctl.text),
              child: const Text('导入')),
        ],
      ),
    );
    ctl.dispose();
    return res;
  }

  Future<String?> _pasteDialog(BuildContext context) async {
    final ctl = TextEditingController();
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('粘贴书源 JSON'),
        content: TextField(
          controller: ctl,
          maxLines: 8,
          minLines: 5,
          style: const TextStyle(fontSize: 12),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, ctl.text),
              child: const Text('导入')),
        ],
      ),
    );
    ctl.dispose();
    return res;
  }

  Future<void> _addRule(BuildContext context, AppState state) async {
    final rule = SourceRule(
      id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
      name: '新规则源',
      base: 'https://',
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
    );
    await _editRule(context, state, rule);
  }

  Future<void> _editRule(
      BuildContext context, AppState state, SourceRule rule) async {
    final result = await Navigator.of(context).push<SourceRule>(
      MaterialPageRoute(builder: (_) => RuleEditorPage(rule: rule)),
    );
    if (result != null) state.upsertRule(result);
  }
}

class _SourceRow extends StatelessWidget {
  final BookSource source;
  final bool enabled;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTest;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  const _SourceRow({
    required this.source,
    required this.enabled,
    required this.onToggle,
    required this.onTest,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<AppState>().theme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.surface.withOpacity(0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.line),
      ),
      child: Row(
        children: [
          Icon(
              source.kind == SourceKind.lightNovel
                  ? Icons.menu_book_outlined
                  : Icons.language_rounded,
              color: theme.ink),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(source.name,
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: theme.ink)),
                const SizedBox(height: 2),
                Text('${kindLabel(source.kind)} · ${source.description}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11.5, color: theme.sub, height: 1.4)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _miniBtn(context, '测试', onTest),
                  if (onEdit != null) _miniBtn(context, '编辑', onEdit!),
                  if (onDelete != null) _miniBtn(context, '删除', onDelete!),
                ],
              ),
              Switch(value: enabled, onChanged: onToggle),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniBtn(BuildContext context, String label, VoidCallback onTap) {
    final theme = context.watch<AppState>().theme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Text(label,
            style: TextStyle(fontSize: 12, color: theme.ink.withOpacity(0.8))),
      ),
    );
  }
}

class RuleEditorPage extends StatefulWidget {
  final SourceRule rule;
  const RuleEditorPage({super.key, required this.rule});

  @override
  State<RuleEditorPage> createState() => _RuleEditorPageState();
}

class _RuleEditorPageState extends State<RuleEditorPage> {
  late final Map<String, TextEditingController> _c = {
    'name': TextEditingController(text: widget.rule.name),
    'base': TextEditingController(text: widget.rule.base),
    'charset': TextEditingController(text: widget.rule.charset),
    'searchUrl': TextEditingController(text: widget.rule.searchUrl),
    'searchListSel': TextEditingController(text: widget.rule.searchListSel),
    'titleSel': TextEditingController(text: widget.rule.titleSel),
    'authorSel': TextEditingController(text: widget.rule.authorSel),
    'bookUrlSel': TextEditingController(text: widget.rule.bookUrlSel),
    'introSel': TextEditingController(text: widget.rule.introSel),
    'tocUrl': TextEditingController(text: widget.rule.tocUrl),
    'tocListSel': TextEditingController(text: widget.rule.tocListSel),
    'contentUrl': TextEditingController(text: widget.rule.contentUrl),
    'contentSel': TextEditingController(text: widget.rule.contentSel),
  };

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<AppState>().theme;
    return Scaffold(
      backgroundColor: theme.scaffoldBg,
      body: SafeArea(
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close_rounded, color: theme.ink)),
                Text('编辑规则源',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: theme.ink)),
                const Spacer(),
                TextButton(
                  onPressed: () {
                    final r = SourceRule(
                      id: widget.rule.id,
                      name: _c['name']!.text.trim().isEmpty
                          ? widget.rule.name
                          : _c['name']!.text.trim(),
                      base: _c['base']!.text.trim(),
                      charset: _c['charset']!.text.trim().isEmpty
                          ? 'utf8'
                          : _c['charset']!.text.trim(),
                      searchUrl: _c['searchUrl']!.text.trim(),
                      searchListSel: _c['searchListSel']!.text.trim(),
                      titleSel: _c['titleSel']!.text.trim(),
                      authorSel: _c['authorSel']!.text.trim(),
                      coverSel: '',
                      coverAttr: 'src',
                      bookUrlSel: _c['bookUrlSel']!.text.trim(),
                      introSel: _c['introSel']!.text.trim(),
                      tocUrl: _c['tocUrl']!.text.trim(),
                      tocListSel: _c['tocListSel']!.text.trim(),
                      chapterSel: 'a',
                      contentUrl: _c['contentUrl']!.text.trim(),
                      contentSel: _c['contentSel']!.text.trim(),
                    );
                    Navigator.pop(context, r);
                  },
                  child: const Text('保存'),
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                children: [
                  Text(
                      '说明：{kw}=搜索词，{bookUrl}=书籍链接，{chapterUrl}=章节链接。选择器用 CSS 语法。',
                      style: TextStyle(
                          fontSize: 12, color: theme.sub, height: 1.5)),
                  const SizedBox(height: 4),
                  Text('多个域名用「,」分隔（自动逐个尝试）；选择器可用「|」分隔多个备选；搜索地址模板也可写多个用「|」分隔。',
                      style: TextStyle(
                          fontSize: 11.5,
                          color: theme.sub.withOpacity(0.75),
                          height: 1.5)),
                  const SizedBox(height: 12),
                  _field(theme, '名称', 'name'),
                  _field(theme, '站点根地址（多个用逗号分隔）', 'base'),
                  _field(theme, '编码（utf8 / gbk）', 'charset'),
                  _field(theme, '搜索地址模板', 'searchUrl'),
                  _field(theme, '搜索结果列表选择器', 'searchListSel'),
                  _field(theme, '书名选择器', 'titleSel'),
                  _field(theme, '作者选择器', 'authorSel'),
                  _field(theme, '书籍链接选择器', 'bookUrlSel'),
                  _field(theme, '简介选择器', 'introSel'),
                  _field(theme, '目录页地址模板', 'tocUrl'),
                  _field(theme, '目录列表选择器', 'tocListSel'),
                  _field(theme, '正文页地址模板', 'contentUrl'),
                  _field(theme, '正文容器选择器', 'contentSel'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(AppTheme theme, String label, String key) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600, color: theme.sub)),
          const SizedBox(height: 6),
          TextField(
            controller: _c[key],
            style: TextStyle(fontSize: 14, color: theme.ink),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: theme.surface,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: theme.line)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: theme.line)),
            ),
          ),
        ],
      ),
    );
  }
}
