import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../widgets/common.dart';
import 'reader_page.dart';

class LocalPage extends StatelessWidget {
  const LocalPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = state.theme;
    final locals = state.shelf.where((b) => b.isLocal).toList();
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
                Text('本地',
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: theme.ink)),
              ],
            ),
            const SizedBox(height: 20),
            _ImportCard(onImport: () => _import(context, state)),
            const SizedBox(height: 22),
            const SectionHeader(eyebrow: 'LOCAL LIBRARY', title: '本地书籍'),
            const SizedBox(height: 16),
            if (locals.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Center(
                    child: EmptyBooks(message: '支持 .txt / .epub，点上方按钮导入')),
              )
            else
              for (final b in locals)
                _LocalRow(
                  book: b,
                  onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => ReaderPage(book: b))),
                ),
          ],
        ),
      ),
    );
  }

  Future<void> _import(BuildContext context, AppState state) async {
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['txt', 'epub'],
        allowMultiple: true,
      );
      if (res == null || res.files.isEmpty) return;
      final scaffold = ScaffoldMessenger.of(context);
      var ok = 0;
      for (final f in res.files) {
        if (f.path == null) continue;
        try {
          final book = await state.localLibrary.import(f.path!);
          state.addToShelf(book);
          ok++;
        } catch (e) {
          scaffold.showSnackBar(SnackBar(content: Text('导入失败：$e')));
        }
      }
      if (ok > 0) scaffold.showSnackBar(SnackBar(content: Text('已导入 $ok 本')));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('选择文件失败：$e')));
      }
    }
  }
}

class _ImportCard extends StatelessWidget {
  final VoidCallback onImport;
  const _ImportCard({required this.onImport});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.onSurface.withOpacity(0.04),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onImport,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: scheme.onSurface.withOpacity(0.12)),
          ),
          child: Row(
            children: [
              Icon(Icons.add_circle_outline_rounded,
                  size: 30, color: scheme.onSurface),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('导入本地书籍',
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurface)),
                    const SizedBox(height: 3),
                    Text('支持 .txt / .epub，自动分章、自动识别编码',
                        style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurface.withOpacity(0.55))),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  color: scheme.onSurface.withOpacity(0.4)),
            ],
          ),
        ),
      ),
    );
  }
}

class _LocalRow extends StatelessWidget {
  final dynamic book;
  final VoidCallback onTap;
  const _LocalRow({required this.book, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            BookCover(url: null, width: 54, height: 72, radius: 10),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(book.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600, color: c)),
                  const SizedBox(height: 4),
                  Text(
                      '${book.chapters.length} 章 · 读到 ${(book.progress * 100).round()}%',
                      style:
                          TextStyle(fontSize: 12, color: c.withOpacity(0.5))),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: c.withOpacity(0.3)),
          ],
        ),
      ),
    );
  }
}
