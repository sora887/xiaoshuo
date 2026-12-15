import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../models/book.dart';
import '../models/search_report.dart';
import '../widgets/common.dart';
import 'book_detail_page.dart';
import 'local_page.dart';
import 'reader_page.dart';
import 'source_manager_page.dart';

class SearchPage extends StatefulWidget {
  final String? initialKeyword;
  const SearchPage({super.key, this.initialKeyword});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  StreamSubscription<SearchUpdate>? _sub;
  int _token = 0;
  bool _loading = false;
  bool _done = false;
  String? _lastQuery;
  final Map<String, SearchUpdate> _reports = {};
  final List<SearchResult> _results = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialKeyword != null) {
      _controller.text = widget.initialKeyword!;
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _doSearch(widget.initialKeyword!));
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _doSearch(String kw) {
    if (kw.trim().isEmpty) return;
    final token = ++_token;
    _sub?.cancel();
    setState(() {
      _loading = true;
      _done = false;
      _lastQuery = kw.trim();
      _reports.clear();
      _results.clear();
    });
    final state = context.read<AppState>();
    _sub = state.searchStream(kw).listen(
      (u) {
        if (token != _token || !mounted) return;
        setState(() {
          _reports[u.sourceId] = u;
          if (u.status == SearchStatus.success) {
            _results.removeWhere((r) => r.sourceId == u.sourceId);
            _results.addAll(u.results);
          }
        });
      },
      onDone: () {
        if (token != _token || !mounted) return;
        setState(() {
          _loading = false;
          _done = true;
        });
      },
      onError: (_) {
        if (token != _token || !mounted) return;
        setState(() {
          _loading = false;
          _done = true;
        });
      },
    );
  }

  int get _finished =>
      _reports.values.where((u) => u.status != SearchStatus.loading).length;
  int get _total => _reports.length;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = state.theme;
    final onlineCount = state.enabledSources().length;
    return Scaffold(
      backgroundColor: theme.scaffoldBg,
      body: GridBackdrop(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _SearchBar(
                controller: _controller,
                focusNode: _focusNode,
                loading: _loading,
                onSearch: () => _doSearch(_controller.text),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Row(
                  children: [
                    Text(
                        onlineCount == 0
                            ? '搜索范围：本地 / 内置书库'
                            : '搜索范围：本地书架 + $onlineCount 个在线源',
                        style: TextStyle(fontSize: 11.5, color: theme.sub)),
                    const Spacer(),
                    if (_loading)
                      Text('$_finished/$_total',
                          style: TextStyle(fontSize: 11.5, color: theme.sub)),
                    if (_done &&
                        _reports.values
                            .any((u) => u.status == SearchStatus.error))
                      TextButton(
                        onPressed: () =>
                            _doSearch(_lastQuery ?? _controller.text),
                        child: const Text('重试', style: TextStyle(fontSize: 12)),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
                  children: [
                    if (_lastQuery != null)
                      _ReportPanel(reports: _reports.values.toList()),
                    if (_results.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text('“$_lastQuery” 的结果（${_results.length}）',
                          style: TextStyle(fontSize: 13, color: theme.sub)),
                      const SizedBox(height: 8),
                      for (final r in _results) _ResultRow(result: r),
                    ],
                    if (_lastQuery == null)
                      _Idle(
                          state: state,
                          onTap: (w) {
                            _controller.text = w;
                            _doSearch(w);
                          }),
                    if (_done && _results.isEmpty)
                      _NoResult(
                        onSources: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => const SourceManagerPage()),
                        ),
                        onLocal: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const LocalPage()),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool loading;
  final VoidCallback onSearch;
  const _SearchBar({
    required this.controller,
    required this.focusNode,
    required this.loading,
    required this.onSearch,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // 刻意不用 BackdropFilter：部分机型上磨砂层会渲染成整块灰色。
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: Icon(Icons.arrow_back_rounded, color: scheme.onSurface),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              height: 44,
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: scheme.surface.withOpacity(0.85),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: scheme.onSurface.withOpacity(0.14)),
              ),
              child: Row(
                children: [
                  Icon(Icons.search_rounded,
                      size: 20, color: scheme.onSurface.withOpacity(0.5)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: controller,
                          builder: (_, v, __) => v.text.isEmpty
                              ? Text('搜索书名 / 作者',
                                  style: TextStyle(
                                      fontSize: 15,
                                      color:
                                          scheme.onSurface.withOpacity(0.35)))
                              : const SizedBox.shrink(),
                        ),
                        // 用 widgets 层的 EditableText 替代 Material TextField：
                        // 真机实测部分 ROM 上 Material TextField 构建即抛
                        // "Null check operator used on a null value"（release）。
                        EditableText(
                          controller: controller,
                          focusNode: focusNode,
                          style: TextStyle(
                              fontSize: 15,
                              color: scheme.onSurface,
                              height: 1.1),
                          cursorColor: scheme.onSurface.withOpacity(0.7),
                          backgroundCursorColor:
                              scheme.onSurface.withOpacity(0.25),
                          keyboardType: TextInputType.text,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => onSearch(),
                          maxLines: 1,
                          autofocus: false,
                          cursorWidth: 1.6,
                        ),
                      ],
                    ),
                  ),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: controller,
                    builder: (_, v, __) => v.text.isEmpty
                        ? const SizedBox(width: 4)
                        : GestureDetector(
                            onTap: controller.clear,
                            child: Icon(Icons.close_rounded,
                                size: 18,
                                color: scheme.onSurface.withOpacity(0.4)),
                          ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          InkWell(
            onTap: loading ? null : onSearch,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: BoxDecoration(
                  color: scheme.onSurface,
                  borderRadius: BorderRadius.circular(20)),
              child: loading
                  ? SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: scheme.surface))
                  : Text('搜索',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: scheme.surface)),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportPanel extends StatelessWidget {
  final List<SearchUpdate> reports;
  const _ReportPanel({required this.reports});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface;
    if (reports.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final u in reports)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: c.withOpacity(0.05),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: c.withOpacity(0.12)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _statusIcon(u, c),
                const SizedBox(width: 6),
                Text(u.sourceName,
                    style:
                        TextStyle(fontSize: 11.5, color: c.withOpacity(0.85))),
                const SizedBox(width: 6),
                Text(_statusText(u),
                    style: TextStyle(fontSize: 11, color: c.withOpacity(0.55))),
              ],
            ),
          ),
      ],
    );
  }

  Widget _statusIcon(SearchUpdate u, Color c) {
    switch (u.status) {
      case SearchStatus.loading:
        return SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(
                strokeWidth: 1.6, color: c.withOpacity(0.6)));
      case SearchStatus.success:
        return Icon(Icons.check_circle_outline_rounded,
            size: 13, color: const Color(0xFF3E8E5A));
      case SearchStatus.skipped:
        return Icon(Icons.remove_circle_outline_rounded,
            size: 13, color: c.withOpacity(0.4));
      case SearchStatus.error:
      case SearchStatus.unavailable:
        return Icon(Icons.error_outline_rounded,
            size: 13, color: const Color(0xFFB4553F));
    }
  }

  String _statusText(SearchUpdate u) {
    switch (u.status) {
      case SearchStatus.loading:
        return '搜索中';
      case SearchStatus.success:
        return '${u.results.length} 条';
      case SearchStatus.skipped:
        return '跳过';
      case SearchStatus.error:
      case SearchStatus.unavailable:
        final e = u.error ?? '失败';
        return e.length > 22 ? '${e.substring(0, 22)}…' : e;
    }
  }
}

class _Idle extends StatelessWidget {
  final AppState state;
  final ValueChanged<String> onTap;
  const _Idle({required this.state, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface;
    if (state.searchHistory.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 40),
        child: Center(
          child: Column(
            children: [
              const EmptyBooks(message: ''),
              const SizedBox(height: 6),
              Text('输入关键词开始搜索',
                  style: TextStyle(fontSize: 13, color: c.withOpacity(0.5))),
              const SizedBox(height: 4),
              Text('本地书架的书也会被一起搜到',
                  style: TextStyle(fontSize: 11.5, color: c.withOpacity(0.4))),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('搜索历史',
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: c.withOpacity(0.7))),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final w in state.searchHistory)
              InkWell(
                onTap: () => onTap(w),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                  decoration: BoxDecoration(
                      color: c.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.withOpacity(0.12))),
                  child: Text(w,
                      style:
                          TextStyle(fontSize: 13, color: c.withOpacity(0.85))),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _NoResult extends StatelessWidget {
  final VoidCallback onSources;
  final VoidCallback onLocal;
  const _NoResult({required this.onSources, required this.onLocal});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        children: [
          Text('没有搜到结果',
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: c.withOpacity(0.8))),
          const SizedBox(height: 6),
          Text('在线书源常因反爬 / 关站 / 换域名失效，上面的状态标签能看到每个源的具体原因。',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12, color: c.withOpacity(0.5), height: 1.5)),
          const SizedBox(height: 16),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton.icon(
                onPressed: onSources,
                icon: const Icon(Icons.tune_rounded, size: 17),
                label: const Text('管理书源'),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: onLocal,
                icon: const Icon(Icons.folder_open_rounded, size: 17),
                label: const Text('导入本地书'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  final SearchResult result;
  const _ResultRow({required this.result});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface;
    final state = context.read<AppState>();
    final isLocal = result.sourceId == 'local';
    final sourceName = isLocal
        ? '本地'
        : state
            .allSources()
            .firstWhere((s) => s.id == result.sourceId,
                orElse: () => state.allSources().first)
            .name;
    return InkWell(
      onTap: () {
        if (isLocal) {
          final book = state.bookById(result.bookId);
          if (book != null) {
            Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ReaderPage(book: book)));
          }
          return;
        }
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => BookDetailPage(result: result)),
        );
      },
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BookCover(url: result.cover, width: 54, height: 72, radius: 10),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(result.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600, color: c)),
                  const SizedBox(height: 4),
                  Text(
                      '${result.author.isEmpty ? '未知作者' : result.author} · $sourceName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(fontSize: 12, color: c.withOpacity(0.5))),
                  if (result.extra != null && result.extra!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(result.extra!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11, color: c.withOpacity(0.45))),
                  ],
                  if (result.intro != null && result.intro!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(result.intro!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12,
                            color: c.withOpacity(0.6),
                            height: 1.4)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
