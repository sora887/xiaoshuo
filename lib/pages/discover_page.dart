import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../models/source.dart';
import '../widgets/common.dart';
import 'reader_page.dart';
import 'search_page.dart';
import 'source_manager_page.dart';

class DiscoverPage extends StatelessWidget {
  const DiscoverPage({super.key});

  static const _hotWords = ['锁情咒', '海猫鸣泣之时', '斗破苍穹', '三体', '无职转生', '龙族', '遮天', 're:从零开始的异世界生活'];

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = state.theme;
    return GridBackdrop(
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
          children: [
            _Header(onSearch: () => _openSearch(context)),
            const SizedBox(height: 26),
            const SectionHeader(eyebrow: 'COLLECTION / REGION', title: '发现'),
            const SizedBox(height: 18),
            _SourceChips(state: state),
            const SizedBox(height: 24),
            _HotWords(onTap: (w) => _openSearch(context, keyword: w)),
            const SizedBox(height: 26),
            const SectionHeader(eyebrow: 'CONTINUE READING'),
            const SizedBox(height: 14),
            _ContinueReading(state: state, theme: theme),
            const SizedBox(height: 60),
            const EmptyBooks(message: '从一个搜索开始，或导入本地书籍'),
          ],
        ),
      ),
    );
  }

  void _openSearch(BuildContext context, {String? keyword}) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => SearchPage(initialKeyword: keyword)));
  }
}

class _Header extends StatelessWidget {
  final VoidCallback onSearch;
  const _Header({required this.onSearch});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        const AppLogo(size: 46),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('星穹文库',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: scheme.onSurface)),
              Text('XINGQIONG · READING ARCHIVE',
                  style: TextStyle(fontSize: 9.5, letterSpacing: 1.6, color: scheme.onSurface.withOpacity(0.5))),
            ],
          ),
        ),
        Material(
          color: scheme.onSurface.withOpacity(0.06),
          shape: const CircleBorder(),
          child: InkWell(
            onTap: onSearch,
            customBorder: const CircleBorder(),
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Icon(Icons.search_rounded, color: scheme.onSurface, size: 22),
            ),
          ),
        ),
      ],
    );
  }
}

class _SourceChips extends StatelessWidget {
  final AppState state;
  const _SourceChips({required this.state});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sources = state.allSources();
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final s in sources)
          _chip(
            context,
            icon: s.kind == SourceKind.lightNovel ? Icons.menu_book_outlined : Icons.language_rounded,
            label: s.name,
            active: state.isSourceEnabled(s),
            onTap: () => state.setSourceEnabled(s.id, !state.isSourceEnabled(s)),
          ),
        _chip(
          context,
          icon: Icons.tune_rounded,
          label: '换源',
          active: true,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SourceManagerPage()),
          ),
        ),
      ],
    );
  }

  Widget _chip(BuildContext context,
      {required IconData icon, required String label, required bool active, required VoidCallback onTap}) {
    final scheme = Theme.of(context).colorScheme;
    final c = scheme.onSurface;
    return Material(
      color: active ? c : c.withOpacity(0.05),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: active ? c : c.withOpacity(0.16)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: active ? scheme.surface : c.withOpacity(0.7)),
              const SizedBox(width: 6),
              Text(label,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: active ? scheme.surface : c.withOpacity(0.85))),
            ],
          ),
        ),
      ),
    );
  }
}

class _HotWords extends StatelessWidget {
  final ValueChanged<String> onTap;
  const _HotWords({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('热门搜索', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.withOpacity(0.7))),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final w in DiscoverPage._hotWords)
              InkWell(
                onTap: () => onTap(w),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                  decoration: BoxDecoration(
                    color: c.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.withOpacity(0.12)),
                  ),
                  child: Text(w, style: TextStyle(fontSize: 13, color: c.withOpacity(0.85))),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ContinueReading extends StatelessWidget {
  final AppState state;
  final dynamic theme;
  const _ContinueReading({required this.state, required this.theme});

  @override
  Widget build(BuildContext context) {
    final hasProgress = state.shelf.where((b) => b.progress > 0 && b.chapters.isNotEmpty).toList();
    if (state.shelf.isEmpty || hasProgress.isEmpty) {
      return Text('暂无阅读记录', style: TextStyle(color: theme.sub, fontSize: 13));
    }
    return SizedBox(
      height: 132,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: hasProgress.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, i) {
          final b = hasProgress[i];
          return _BookTile(
            book: b,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => ReaderPage(book: b)),
            ),
          );
        },
      ),
    );
  }
}

class _BookTile extends StatelessWidget {
  final dynamic book;
  final VoidCallback onTap;
  const _BookTile({required this.book, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 104,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BookCover(url: book.cover, width: 104, height: 92, radius: 12),
            const SizedBox(height: 8),
            Text(book.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c)),
            Text('读到 ${(book.progress * 100).round()}%', style: TextStyle(fontSize: 11, color: c.withOpacity(0.5))),
          ],
        ),
      ),
    );
  }
}
