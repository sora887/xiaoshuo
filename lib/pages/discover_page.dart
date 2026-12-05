import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../widgets/common.dart';
import '../widgets/iso_shelf.dart';
import 'local_page.dart';
import 'reader_page.dart';
import 'search_page.dart';
import 'source_manager_page.dart';

class DiscoverPage extends StatefulWidget {
  const DiscoverPage({super.key});

  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> {
  bool _showShelf = true;

  void _openSearch([String? keyword]) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => SearchPage(initialKeyword: keyword)),
    );
  }

  void _openSources() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SourceManagerPage()),
    );
  }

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
            const _Header(),
            const SizedBox(height: 26),
            const SectionHeader(eyebrow: 'COLLECTION / REGION', title: '发现'),
            const SizedBox(height: 16),
            _DiscoveryToolbar(
              showShelf: _showShelf,
              onCategory: _openSources,
              onFilter: _openSources,
              onView: () => setState(() => _showShelf = !_showShelf),
            ),
            const SizedBox(height: 8),
            if (_showShelf)
              LayoutBuilder(
                builder: (context, constraints) => IsoShelf(
                  width: constraints.maxWidth,
                  height: (constraints.maxWidth * .92).clamp(280.0, 360.0),
                  books: 13,
                  crest: 6,
                  onTapBook: () => _openSearch(),
                ),
              )
            else
              const SizedBox(height: 180),
            const SizedBox(height: 2),
            Text(
              _showShelf ? '书架已就位，点一下开始找书' : '已切换为紧凑视图',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: theme.sub.withOpacity(.75)),
            ),
            const SizedBox(height: 22),
            const SectionHeader(eyebrow: 'QUICK START'),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _ActionCard(
                    icon: Icons.search_rounded,
                    title: '搜索书籍',
                    subtitle: '多源搜索 / 换源',
                    onTap: () => _openSearch(),
                  ),
                ),
                const SizedBox(width: 12),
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

class _DiscoveryToolbar extends StatelessWidget {
  final bool showShelf;
  final VoidCallback onCategory;
  final VoidCallback onFilter;
  final VoidCallback onView;

  const _DiscoveryToolbar({
    required this.showShelf,
    required this.onCategory,
    required this.onFilter,
    required this.onView,
  });

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface;
    return GlassCard(
      radius: 16,
      blur: 14,
      opacity: .58,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          InkWell(
            onTap: onCategory,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.folder_outlined,
                      size: 19, color: c.withOpacity(.78)),
                  const SizedBox(width: 9),
                  Text('最近更新',
                      style: TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600, color: c)),
                  const SizedBox(width: 5),
                  Icon(Icons.keyboard_arrow_down_rounded,
                      size: 18, color: c.withOpacity(.55)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Container(height: 1, color: c.withOpacity(.10))),
          const SizedBox(width: 6),
          Container(
            width: 34,
            height: 5,
            decoration: BoxDecoration(
                color: c.withOpacity(.10),
                borderRadius: BorderRadius.circular(3)),
          ),
          IconButton(
            tooltip: '书源与筛选',
            onPressed: onFilter,
            icon: Icon(Icons.tune_rounded, size: 20, color: c.withOpacity(.72)),
          ),
          IconButton(
            tooltip: showShelf ? '切换紧凑视图' : '显示书架',
            onPressed: onView,
            icon: Icon(
                showShelf
                    ? Icons.grid_view_rounded
                    : Icons.view_agenda_outlined,
                size: 20,
                color: c.withOpacity(.72)),
          ),
        ],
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
