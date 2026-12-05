import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../models/book.dart';
import '../widgets/common.dart';
import '../widgets/iso_shelf.dart';
import 'book_detail_page.dart';
import 'reader_page.dart';
import 'search_page.dart';

class BookshelfPage extends StatelessWidget {
  const BookshelfPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = state.theme;
    final books = state.shelf;
    return GridBackdrop(
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
          children: [
            Row(
              children: [
                const AppLogo(size: 46),
                const SizedBox(width: 12),
                Text('书架',
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: theme.ink)),
                const Spacer(),
                Text('${books.length} 本',
                    style: TextStyle(fontSize: 13, color: theme.sub)),
              ],
            ),
            const SizedBox(height: 20),
            if (books.isEmpty)
              LayoutBuilder(
                builder: (context, constraints) => Column(
                  children: [
                    const SizedBox(height: 12),
                    IsoShelf(
                      width: constraints.maxWidth,
                      height: (constraints.maxWidth * .92).clamp(280.0, 350.0),
                      books: 13,
                      crest: 6,
                      onTapBook: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const SearchPage()),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('书架空空的，点一下去找第一本书',
                        style: TextStyle(fontSize: 13, color: theme.sub)),
                  ],
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  childAspectRatio: 0.52,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 20,
                ),
                itemCount: books.length,
                itemBuilder: (context, i) => _ShelfCard(book: books[i]),
              ),
          ],
        ),
      ),
    );
  }
}

class _ShelfCard extends StatelessWidget {
  final BookMeta book;
  const _ShelfCard({required this.book});

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final c = Theme.of(context).colorScheme.onSurface;
    final progress = book.progress;
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => book.isLocal || book.chapters.isNotEmpty
              ? ReaderPage(book: book)
              : BookDetailPage(book: book),
        ),
      ),
      onLongPress: () => _confirmRemove(context, state),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              BookCover(
                  url: book.cover,
                  width: double.infinity,
                  height: 150,
                  radius: 12),
              if (book.isLocal)
                Positioned(
                  left: 8,
                  top: 8,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                        color: c.withOpacity(0.85),
                        borderRadius: BorderRadius.circular(8)),
                    child: Text('本地',
                        style: TextStyle(
                            fontSize: 10,
                            color: Theme.of(context).colorScheme.surface)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(book.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w600, color: c)),
          const SizedBox(height: 3),
          Text(book.author.isEmpty ? book.sourceName ?? '' : book.author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: c.withOpacity(0.5))),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: progress.clamp(0, 1),
              minHeight: 3,
              backgroundColor: c.withOpacity(0.12),
              valueColor: AlwaysStoppedAnimation(c.withOpacity(0.7)),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmRemove(BuildContext context, AppState state) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('移出书架'),
        content: Text('把《${book.title}》从书架移除？（不删除本地文件）'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
            onPressed: () {
              state.removeFromShelf(book.id);
              Navigator.pop(ctx);
            },
            child: const Text('移除'),
          ),
        ],
      ),
    );
  }
}
