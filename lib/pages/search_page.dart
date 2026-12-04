import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../models/book.dart';
import '../widgets/common.dart';
import 'book_detail_page.dart';
import 'source_manager_page.dart';

class SearchPage extends StatefulWidget {
  final String? initialKeyword;
  const SearchPage({super.key, this.initialKeyword});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _controller = TextEditingController();
  bool _loading = false;
  String? _error;
  List<SearchResult> _results = [];
  String? _lastQuery;

  @override
  void initState() {
    super.initState();
    if (widget.initialKeyword != null) {
      _controller.text = widget.initialKeyword!;
      WidgetsBinding.instance.addPostFrameCallback((_) => _doSearch(widget.initialKeyword!));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _doSearch(String kw) async {
    if (kw.trim().isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
      _lastQuery = kw.trim();
    });
    try {
      final results = await context.read<AppState>().search(kw);
      if (!mounted) return;
      setState(() {
        _results = results;
        _loading = false;
        if (results.isEmpty) _error = '没有搜到结果，试试换关键词或换源';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '搜索失败：$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = state.theme;
    return Scaffold(
      backgroundColor: theme.scaffoldBg,
      body: GridBackdrop(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _SearchBar(
                controller: _controller,
                loading: _loading,
                onSearch: () => _doSearch(_controller.text),
                onClear: () => _controller.clear(),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
                  children: [
                    if (_results.isEmpty && !_loading && _error == null)
                      _History(state: state, onTap: (w) {
                        _controller.text = w;
                        _doSearch(w);
                      }),
                    if (_loading) _LoadingList(),
                    if (_error != null && !_loading)
                      _SearchEmpty(
                        message: _error!,
                        onSources: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const SourceManagerPage()),
                        ),
                        onBack: () => Navigator.of(context).pop(),
                      ),
                    if (_results.isNotEmpty) ...[
                      Text('“$_lastQuery” 的结果（${_results.length}）',
                          style: TextStyle(fontSize: 13, color: theme.sub)),
                      const SizedBox(height: 12),
                      for (final r in _results) _ResultRow(result: r),
                    ],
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
  final bool loading;
  final VoidCallback onSearch;
  final VoidCallback onClear;
  const _SearchBar({required this.controller, required this.loading, required this.onSearch, required this.onClear});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: Icon(Icons.arrow_back_rounded, color: scheme.onSurface),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: GlassCard(
              radius: 22,
              blur: 14,
              opacity: 0.7,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, size: 20, color: scheme.onSurface.withOpacity(0.5)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => onSearch(),
                      style: TextStyle(fontSize: 15, color: scheme.onSurface),
                      decoration: InputDecoration(
                        hintText: '搜索书名 / 作者',
                        hintStyle: TextStyle(color: scheme.onSurface.withOpacity(0.4)),
                        border: InputBorder.none,
                        isCollapsed: true,
                      ),
                    ),
                  ),
                  if (controller.text.isNotEmpty)
                    GestureDetector(onTap: onClear, child: Icon(Icons.close_rounded, size: 18, color: scheme.onSurface.withOpacity(0.4))),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          InkWell(
            onTap: loading ? null : onSearch,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: BoxDecoration(color: scheme.onSurface, borderRadius: BorderRadius.circular(20)),
              child: loading
                  ? SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: scheme.surface))
                  : Text('搜索', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: scheme.surface)),
            ),
          ),
        ],
      ),
    );
  }
}

class _History extends StatelessWidget {
  final AppState state;
  final ValueChanged<String> onTap;
  const _History({required this.state, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface;
    if (state.searchHistory.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 60),
        child: Center(child: EmptyBooks(message: '输入关键词开始搜索')),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('搜索历史', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.withOpacity(0.7))),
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
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                  decoration: BoxDecoration(color: c.withOpacity(0.05), borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.withOpacity(0.12))),
                  child: Text(w, style: TextStyle(fontSize: 13, color: c.withOpacity(0.85))),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _LoadingList extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < 6; i++) ...[
          Row(
            children: [
              const Skeleton(width: 54, height: 72, radius: 10),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Skeleton(width: 180, height: 16),
                    SizedBox(height: 8),
                    Skeleton(width: 120, height: 12),
                    SizedBox(height: 8),
                    Skeleton(width: 220, height: 12),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
      ],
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
    final sourceName = state.allSources().firstWhere((s) => s.id == result.sourceId,
        orElse: () => state.allSources().first).name;
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => BookDetailPage(result: result)),
      ),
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
                  Text(result.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c)),
                  const SizedBox(height: 4),
                  Text('${result.author.isEmpty ? '未知作者' : result.author} · $sourceName',
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: c.withOpacity(0.5))),
                  if (result.intro != null && result.intro!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(result.intro!, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: c.withOpacity(0.6), height: 1.4)),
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

class _SearchEmpty extends StatelessWidget {
  final String message;
  final VoidCallback onSources;
  final VoidCallback onBack;
  const _SearchEmpty({required this.message, required this.onSources, required this.onBack});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: Column(
        children: [
          const EmptyBooks(message: ''),
          const SizedBox(height: 14),
          Text(message, textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: c.withOpacity(0.65), height: 1.5)),
          const SizedBox(height: 8),
          Text('在线书源常因反爬 / 关站 / 换域名而失效，可换源重试，或改用本地导入',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: c.withOpacity(0.45), height: 1.5)),
          const SizedBox(height: 18),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton.icon(
                onPressed: onSources,
                icon: const Icon(Icons.tune_rounded, size: 17),
                label: const Text('换源 / 管理书源'),
              ),
              const SizedBox(width: 10),
              TextButton(onPressed: onBack, child: const Text('返回')),
            ],
          ),
        ],
      ),
    );
  }
}
