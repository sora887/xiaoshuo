import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../models/book.dart';
import '../widgets/common.dart';
import 'local_page.dart';
import 'reader_page.dart';
import 'search_page.dart';
import 'source_manager_page.dart';

class DiscoverPage extends StatelessWidget {
  const DiscoverPage({super.key});

  static const _hotWords = ['西游记', '三国演义', '世说新语'];

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = state.theme;
    final online = state.enabledSources();
    return GridBackdrop(
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
          children: [
            const _Header(),
            const SizedBox(height: 26),
            const SectionHeader(eyebrow: 'COLLECTION / REGION', title: '发现'),
            const SizedBox(height: 16),
            _SearchEntry(onTap: () => _openSearch(context)),
            const SizedBox(height: 14),
            _SourceOverview(
              onlineCount: online.length,
              names: online.map((s) => s.name).take(4).toList(),
              onManage: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SourceManagerPage()),
              ),
            ),
            const SizedBox(height: 22),
            const SectionHeader(eyebrow: 'BUILT-IN LIBRARY', title: '内置书库'),
            const SizedBox(height: 6),
            Text('公有领域精校文本，无需联网，装好即可读',
                style: TextStyle(fontSize: 12, color: theme.sub)),
            const SizedBox(height: 12),
            for (final b in state.shelf.where((b) => b.sourceName == '内置书库'))
              _BuiltinRow(
                  book: b,
                  onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => ReaderPage(book: b)),
                      )),
            const SizedBox(height: 22),
            const SectionHeader(eyebrow: 'QUICK START'),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _ActionCard(
                    icon: Icons.folder_open_rounded,
                    title: '本地导入',
                    subtitle: 'TXT / EPUB',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const LocalPage()),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ActionCard(
                    icon: Icons.tune_rounded,
                    title: '书源管理',
                    subtitle: '换源 / 导入规则',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const SourceManagerPage()),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Text('热门搜索',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: theme.sub)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final w in _hotWords)
                  InkWell(
                    onTap: () => _openSearch(context, keyword: w),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 13, vertical: 8),
                      decoration: BoxDecoration(
                        color: theme.ink.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: theme.ink.withOpacity(0.12)),
                      ),
                      child: Text(w,
                          style: TextStyle(
                              fontSize: 13,
                              color: theme.ink.withOpacity(0.85))),
                    ),
                  ),
              ],
            ),
            if (state.shelf
                .any((b) => b.progress > 0 && b.chapters.isNotEmpty)) ...[
              const SizedBox(height: 26),
              const SectionHeader(eyebrow: 'CONTINUE READING'),
              const SizedBox(height: 12),
              _ContinueReading(state: state),
            ],
          ],
        ),
      ),
    );
  }

  void _openSearch(BuildContext context, {String? keyword}) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => SearchPage(initialKeyword: keyword)),
    );
  }
}

/// 内置书库条目：点开直接进阅读器。
class _BuiltinRow extends StatelessWidget {
  final BookMeta book;
  final VoidCallback onTap;
  const _BuiltinRow({required this.book, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 62,
              decoration: BoxDecoration(
                color: c.withOpacity(0.06),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: c.withOpacity(0.14)),
              ),
              child: Icon(Icons.auto_stories_rounded,
                  size: 24, color: c.withOpacity(0.45)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(book.title,
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600, color: c)),
                  const SizedBox(height: 3),
                  Text('${book.author} · ${book.chapters.length} 章 · 内置',
                      style:
                          TextStyle(fontSize: 12, color: c.withOpacity(0.5))),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: c.withOpacity(0.35)),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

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
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface)),
              Text('XINGQIONG · READING ARCHIVE',
                  style: TextStyle(
                      fontSize: 9.5,
                      letterSpacing: 1.6,
                      color: scheme.onSurface.withOpacity(0.5))),
            ],
          ),
        ),
        Material(
          color: scheme.onSurface.withOpacity(0.06),
          shape: const CircleBorder(),
          child: InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SearchPage()),
            ),
            customBorder: const CircleBorder(),
            child: Padding(
              padding: const EdgeInsets.all(13),
              child:
                  Icon(Icons.search_rounded, color: scheme.onSurface, size: 22),
            ),
          ),
        ),
      ],
    );
  }
}

class _SearchEntry extends StatelessWidget {
  final VoidCallback onTap;
  const _SearchEntry({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface;
    return GlassCard(
      radius: 18,
      blur: 14,
      opacity: 0.6,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Row(
          children: [
            Icon(Icons.search_rounded, size: 22, color: c.withOpacity(0.6)),
            const SizedBox(width: 12),
            Expanded(
              child: Text('搜索书名 / 作者（本地 + 在线源）',
                  style: TextStyle(fontSize: 14, color: c.withOpacity(0.55))),
            ),
            Icon(Icons.chevron_right_rounded, color: c.withOpacity(0.35)),
          ],
        ),
      ),
    );
  }
}

class _SourceOverview extends StatelessWidget {
  final int onlineCount;
  final List<String> names;
  final VoidCallback onManage;
  const _SourceOverview(
      {required this.onlineCount, required this.names, required this.onManage});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface;
    return InkWell(
      onTap: onManage,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Row(
          children: [
            Icon(Icons.language_rounded, size: 17, color: c.withOpacity(0.6)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                onlineCount == 0
                    ? '没有启用任何在线书源，点右侧管理'
                    : '在线源 $onlineCount 个：${names.join(' / ')}${onlineCount > names.length ? ' …' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: c.withOpacity(0.6)),
              ),
            ),
            TextButton(
              onPressed: onManage,
              child: const Text('管理', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface;
    return GlassCard(
      radius: 16,
      blur: 14,
      opacity: .62,
      padding: const EdgeInsets.all(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Row(
          children: [
            Icon(icon, size: 23, color: c.withOpacity(.8)),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w700, color: c)),
                  const SizedBox(height: 3),
                  Text(subtitle,
                      style:
                          TextStyle(fontSize: 11.5, color: c.withOpacity(.5))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContinueReading extends StatelessWidget {
  final AppState state;
  const _ContinueReading({required this.state});

  @override
  Widget build(BuildContext context) {
    final books = state.shelf
        .where((b) => b.progress > 0 && b.chapters.isNotEmpty)
        .toList();
    return SizedBox(
      height: 132,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: books.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, i) {
          final b = books[i];
          return GestureDetector(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => ReaderPage(book: b)),
            ),
            child: SizedBox(
              width: 104,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BookCover(url: b.cover, width: 104, height: 92, radius: 12),
                  const SizedBox(height: 8),
                  Text(b.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600)),
                  Text('读到 ${(b.progress * 100).round()}%',
                      style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withOpacity(.5))),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
