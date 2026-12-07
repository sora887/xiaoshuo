import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/utils.dart';
import '../models/book.dart';
import '../models/search_report.dart';
import '../models/source.dart';
import '../widgets/common.dart';
import 'dart:async';

import 'reader_page.dart';

class BookDetailPage extends StatefulWidget {
  final SearchResult? result;
  final BookMeta? book;
  const BookDetailPage({super.key, this.result, this.book});

  @override
  State<BookDetailPage> createState() => _BookDetailPageState();
}

class _BookDetailPageState extends State<BookDetailPage> {
  BookMeta? _book;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _book = widget.book;
    _load();
  }

  BookSource? _source() {
    if (_book == null) return null;
    final state = context.read<AppState>();
    for (final s in state.allSources()) {
      if (s.id == _book!.sourceId) return s;
    }
    return null;
  }

  Future<void> _load() async {
    if (widget.book != null) {
      setState(() => _loading = false);
      return;
    }
    final r = widget.result!;
    final state = context.read<AppState>();
    if (r.sourceId == 'local') {
      final local = state.bookById(r.bookId);
      if (local == null) {
        setState(() {
          _loading = false;
          _error = '本地书籍不存在（可能已被移除）';
        });
        return;
      }
      setState(() {
        _book = local;
        _loading = false;
      });
      return;
    }
    BookSource? src;
    for (final s in state.allSources()) {
      if (s.id == r.sourceId) {
        src = s;
        break;
      }
    }
    if (src == null) {
      setState(() {
        _loading = false;
        _error = '书源已失效，请重新搜索或换源';
      });
      return;
    }
    try {
      final detail = await src.detail(r);
      if (!mounted) return;
      setState(() {
        _book = detail;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '获取书籍信息失败：$e';
      });
    }
  }

  Future<void> _downloadAndImport() async {
    final book = _book!;
    final src = _source();
    if (src == null || !src.supportsFullDownload) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(const SnackBar(content: Text('正在下载整本，请稍候…')));
    try {
      final text = await src.downloadText(SearchResult(
        sourceId: book.sourceId,
        bookId: book.bookId,
        title: book.title,
        author: book.author,
      ));
      final chapters = splitLocalChapters(text);
      if (chapters.isEmpty) throw Exception('下载内容为空');
      final state = context.read<AppState>();
      final dirName = 'down_${DateTime.now().millisecondsSinceEpoch}';
      final localDir = await state.localLibrary.importText(
        dirName: dirName,
        title: book.title,
        author: book.author,
        chapters: chapters,
      );
      final localBook = BookMeta(
        id: 'local|$dirName',
        sourceId: 'local',
        bookId: book.title,
        title: book.title,
        author: book.author.isEmpty ? '网络下载' : book.author,
        cover: book.cover,
        isLocal: true,
        localBookDir: localDir,
        chapters: [
          for (var i = 0; i < chapters.length; i++)
            Chapter(id: '$i', title: chapters[i].$1, index: i)
        ],
        sourceName: '本地',
      );
      state.addToShelf(localBook);
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(
          content: Text('《${book.title}》已下载并导入本地（${chapters.length} 章）')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('下载失败：$e')));
    }
  }

  Future<void> _switchSource() async {
    final book = _book;
    if (book == null) return;
    final state = context.read<AppState>();
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _SwitchSourceSheet(
        title: book.title,
        currentSourceId: book.sourceId,
        state: state,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = state.theme;
    final book = _book;
    return Scaffold(
      backgroundColor: theme.scaffoldBg,
      body: GridBackdrop(
        child: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(30),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const EmptyBooks(message: ''),
                            const SizedBox(height: 10),
                            Text(_error!,
                                textAlign: TextAlign.center,
                                style: TextStyle(color: theme.sub)),
                            const SizedBox(height: 16),
                            TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('返回')),
                          ],
                        ),
                      ),
                    )
                  : book == null
                      ? const SizedBox()
                      : _Detail(
                          book: book,
                          sourceName: _source()?.name ?? book.sourceName ?? '',
                          inShelf: state.inShelf(book.id),
                          supportsDownload:
                              _source()?.supportsFullDownload ?? false,
                          onShelf: () {
                            state.addToShelf(book);
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('已加入书架')));
                          },
                          onRead: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => ReaderPage(book: book))),
                          onDownload: _downloadAndImport,
                          onSwitchSource: _switchSource,
                        ),
        ),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  final BookMeta book;
  final String sourceName;
  final bool inShelf;
  final bool supportsDownload;
  final VoidCallback onShelf;
  final VoidCallback onRead;
  final VoidCallback onDownload;
  final VoidCallback onSwitchSource;
  const _Detail({
    required this.book,
    required this.sourceName,
    required this.inShelf,
    required this.supportsDownload,
    required this.onShelf,
    required this.onRead,
    required this.onDownload,
    required this.onSwitchSource,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme.onSurface;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
      children: [
        Row(
          children: [
            IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.arrow_back_rounded, color: c)),
            Text(book.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w700, color: c)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BookCover(url: book.cover, width: 108, height: 150, radius: 14),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(book.title,
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: c,
                          height: 1.25)),
                  const SizedBox(height: 6),
                  Text(
                      '${book.author.isEmpty ? '未知作者' : book.author} · $sourceName',
                      style: TextStyle(
                          fontSize: 12.5, color: c.withOpacity(0.55))),
                  const SizedBox(height: 6),
                  Text('${book.chapters.length} 章',
                      style: TextStyle(
                          fontSize: 12.5, color: c.withOpacity(0.55))),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _btn(context, Icons.bookmark_add_outlined,
                          inShelf ? '已在书架' : '加入书架', onShelf),
                      _btn(context, Icons.play_arrow_rounded, '开始阅读', onRead),
                      _btn(context, Icons.swap_horiz_rounded, '更换来源',
                          onSwitchSource),
                      if (supportsDownload)
                        _btn(context, Icons.download_rounded, '下载整本',
                            onDownload),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        if (book.intro != null && book.intro!.isNotEmpty) ...[
          const SizedBox(height: 22),
          const SectionHeader(eyebrow: 'INTRO'),
          const SizedBox(height: 10),
          Text(book.intro!,
              style: TextStyle(
                  fontSize: 13.5, color: c.withOpacity(0.7), height: 1.6)),
        ],
        const SizedBox(height: 22),
        SectionHeader(
            eyebrow: 'CHAPTERS', title: '目录（${book.chapters.length}）'),
        const SizedBox(height: 12),
        if (book.chapters.isEmpty)
          Text('暂无目录', style: TextStyle(color: c.withOpacity(0.5)))
        else
          for (final ch in book.chapters)
            InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      ReaderPage(book: book, initialChapter: ch.index),
                ),
              ),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Text(ch.title,
                    style: TextStyle(fontSize: 14, color: c.withOpacity(0.85))),
              ),
            ),
      ],
    );
  }

  Widget _btn(
      BuildContext context, IconData icon, String label, VoidCallback onTap) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
            color: scheme.onSurface.withOpacity(0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.onSurface.withOpacity(0.14))),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: scheme.onSurface),
            const SizedBox(width: 5),
            Text(label,
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface)),
          ],
        ),
      ),
    );
  }
}

/// 「更换来源」底部弹窗：用书名跨源搜索，列出其它源的候选结果。
class _SwitchSourceSheet extends StatefulWidget {
  final String title;
  final String currentSourceId;
  final AppState state;
  const _SwitchSourceSheet({
    required this.title,
    required this.currentSourceId,
    required this.state,
  });

  @override
  State<_SwitchSourceSheet> createState() => _SwitchSourceSheetState();
}

class _SwitchSourceSheetState extends State<_SwitchSourceSheet> {
  final Map<String, SearchUpdate> _reports = {};
  StreamSubscription<SearchUpdate>? _sub;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _sub = widget.state.searchStream(widget.title).listen((u) {
      if (!mounted) return;
      setState(() => _reports[u.sourceId] = u);
    }, onDone: () {
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  bool _match(SearchResult r) {
    final t = r.title.replaceAll(RegExp(r'\s'), '');
    final b = widget.title.replaceAll(RegExp(r'\s'), '');
    return t.contains(b) || b.contains(t);
  }

  List<SearchResult> get _candidates {
    final out = <SearchResult>[];
    for (final u in _reports.values) {
      if (u.status != SearchStatus.success) continue;
      if (u.sourceId == widget.currentSourceId) continue;
      for (final r in u.results) {
        if (_match(r)) {
          out.add(r);
          break; // 每个源取第一个匹配项
        }
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.state.theme;
    final c = theme.ink;
    final candidates = _candidates;
    return Container(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75),
      decoration: BoxDecoration(
        color: theme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                  color: theme.line, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 12),
          Text('更换来源 · “${widget.title}”',
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700, color: c)),
          const SizedBox(height: 4),
          Text(_loading ? '正在其它书源搜索同名书…' : '搜索完成',
              style: TextStyle(fontSize: 12, color: theme.sub)),
          const Divider(height: 18),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              children: [
                if (candidates.isEmpty && !_loading)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                        child: Text('其它源暂未找到同名书',
                            style: TextStyle(color: theme.sub))),
                  )
                else
                  for (final r in candidates)
                    ListTile(
                      dense: true,
                      leading: BookCover(
                          url: r.cover, width: 40, height: 54, radius: 8),
                      title: Text(r.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 14, color: c)),
                      subtitle: Text(
                          '${r.author.isEmpty ? '未知作者' : r.author} · ${_reports[r.sourceId]?.sourceName ?? r.sourceId}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 11.5, color: c.withOpacity(0.5))),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => BookDetailPage(result: r)),
                        );
                      },
                    ),
                if (_loading)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Center(
                        child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
