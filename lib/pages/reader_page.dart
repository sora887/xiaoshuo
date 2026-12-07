import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/app_theme.dart';
import '../models/book.dart';
import '../widgets/common.dart';

class ReaderPage extends StatefulWidget {
  final BookMeta book;
  final int? initialChapter;
  const ReaderPage({super.key, required this.book, this.initialChapter});

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  late BookMeta _book;
  late int _index;
  String _content = '';
  bool _loading = true;
  String? _error;
  bool _showControls = false;
  final _scroll = ScrollController();
  int _lastSaved = 0;

  @override
  void initState() {
    super.initState();
    _book = widget.book;
    _index = (widget.initialChapter ?? _book.chapterIndex)
        .clamp(0, _book.chapters.isEmpty ? 0 : _book.chapters.length - 1);
    _scroll.addListener(_onScroll);
    _loadChapter();
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    // 节流保存进度
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastSaved > 2000) {
      _lastSaved = now;
      _saveProgress();
    }
  }

  void _saveProgress() {
    if (_book.chapters.isEmpty) return;
    final n = _book.chapters.length;
    final max = _scroll.hasClients ? _scroll.position.maxScrollExtent : 0.0;
    final off = _scroll.hasClients ? _scroll.position.pixels : 0.0;
    final frac = max > 0 ? (off / max).clamp(0.0, 1.0) : 0.0;
    final progress = ((_index + frac) / n).clamp(0.0, 1.0);
    context.read<AppState>().updateProgress(_book.id, _index, progress);
  }

  Future<void> _loadChapter() async {
    setState(() {
      _loading = true;
      _error = null;
      _showControls = false;
    });
    try {
      final state = context.read<AppState>();
      final ch = _book.chapters[_index];
      String text;
      if (_book.isLocal) {
        text = await state.localLibrary.chapterContent(_book, ch);
      } else {
        final matches =
            state.allSources().where((s) => s.id == _book.sourceId).toList();
        if (matches.isEmpty) throw Exception('书源已失效，请换源');
        text = await matches.first.chapterContent(_book, ch);
      }
      if (!mounted) return;
      setState(() {
        _content = text;
        _loading = false;
      });
      _saveProgress();
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  void _goTo(int i) {
    if (i < 0 || i >= _book.chapters.length) return;
    setState(() => _index = i);
    _loadChapter();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = state.theme;
    return Scaffold(
      backgroundColor: theme.readerBg,
      body: Stack(
        children: [
          _background(state, theme),
          SafeArea(
            child: GestureDetector(
              onTap: () => setState(() => _showControls = !_showControls),
              behavior: HitTestBehavior.translucent,
              child: _body(state, theme),
            ),
          ),
          if (_showControls) _topBar(theme),
          if (_showControls) _bottomBar(theme),
        ],
      ),
    );
  }

  Widget _background(AppState state, AppTheme theme) {
    if (state.wallpaperEnabled && state.wallpaperPath != null) {
      Widget img;
      switch (state.wallpaperFit) {
        case WallpaperFit.center:
          img = Image.file(File(state.wallpaperPath!),
              fit: BoxFit.none, alignment: Alignment.center);
          break;
        case WallpaperFit.tile:
          img = Image.file(File(state.wallpaperPath!),
              fit: BoxFit.none, repeat: ImageRepeat.repeat);
          break;
        case WallpaperFit.fill:
        case WallpaperFit.stretch:
          img = Image.file(File(state.wallpaperPath!), fit: BoxFit.fill);
          break;
        case WallpaperFit.cover:
          img = Image.file(File(state.wallpaperPath!), fit: BoxFit.cover);
      }
      if (state.wallpaperBlur > 0) {
        img = ImageFiltered(
          imageFilter: ui.ImageFilter.blur(
              sigmaX: state.wallpaperBlur, sigmaY: state.wallpaperBlur),
          child: img,
        );
      }
      // 磨砂玻璃主题：再叠一层半透明遮罩，保证文字可读。
      return Stack(
        fit: StackFit.expand,
        children: [
          img,
          Container(
              color:
                  theme.readerBg.withOpacity(theme.id == 'milk' ? 0.55 : 0.25)),
        ],
      );
    }
    return Container(color: theme.readerBg);
  }

  Widget _body(AppState state, AppTheme theme) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: theme.readerSub)),
              const SizedBox(height: 16),
              TextButton(onPressed: _loadChapter, child: const Text('重试')),
            ],
          ),
        ),
      );
    }
    final paragraphs = _content
        .split(RegExp(r'\n+'))
        .where((p) => p.trim().isNotEmpty)
        .toList();
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 120),
      children: [
        Text(
          _book.chapters[_index].title,
          style: TextStyle(
              fontSize: state.readerFontSize + 4,
              fontWeight: FontWeight.w700,
              color: theme.readerInk,
              height: state.readerLineHeight),
        ),
        const SizedBox(height: 18),
        for (final p in paragraphs)
          Padding(
            padding: EdgeInsets.only(bottom: state.readerParaSpacing),
            child: Text(
              p,
              style: TextStyle(
                fontSize: state.readerFontSize,
                height: state.readerLineHeight,
                color: theme.readerInk,
                letterSpacing: 0.2,
              ),
            ),
          ),
        const SizedBox(height: 20),
        _nextChapterButton(theme),
      ],
    );
  }

  Widget _nextChapterButton(AppTheme theme) {
    final isLast = _index >= _book.chapters.length - 1;
    return Center(
      child: TextButton.icon(
        onPressed: isLast ? null : () => _goTo(_index + 1),
        icon: Icon(Icons.arrow_downward_rounded,
            size: 18, color: theme.readerSub),
        label: Text(isLast ? '已是最后一章' : '下一章',
            style: TextStyle(color: theme.readerSub)),
      ),
    );
  }

  Widget _topBar(AppTheme theme) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: GlassCard(
        radius: 0,
        blur: 20,
        opacity: 0.85,
        padding: EdgeInsets.only(
            top: MediaQuery.of(context).padding.top + 6,
            bottom: 8,
            left: 8,
            right: 8),
        child: Row(
          children: [
            IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.arrow_back_rounded, color: theme.readerInk)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_book.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: theme.readerInk)),
                  Text(_book.chapters[_index].title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: theme.readerSub)),
                ],
              ),
            ),
            Text('${_index + 1}/${_book.chapters.length}',
                style: TextStyle(fontSize: 12, color: theme.readerSub)),
          ],
        ),
      ),
    );
  }

  Widget _bottomBar(AppTheme theme) {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: GlassCard(
        radius: 0,
        blur: 20,
        opacity: 0.85,
        padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).padding.bottom + 6,
            top: 8,
            left: 8,
            right: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _barBtn(theme, Icons.menu_rounded, '目录', () => _showToc()),
            _barBtn(theme, Icons.chevron_left_rounded, '上一章',
                _index > 0 ? () => _goTo(_index - 1) : null),
            _barBtn(theme, Icons.tune_rounded, '设置', () => _showSettings()),
            _barBtn(
                theme,
                Icons.chevron_right_rounded,
                '下一章',
                _index < _book.chapters.length - 1
                    ? () => _goTo(_index + 1)
                    : null),
          ],
        ),
      ),
    );
  }

  Widget _barBtn(
      AppTheme theme, IconData icon, String label, VoidCallback? onTap) {
    final enabled = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 22,
                color: theme.readerInk.withOpacity(enabled ? 1 : 0.3)),
            Text(label,
                style: TextStyle(
                    fontSize: 11,
                    color: theme.readerInk.withOpacity(enabled ? 0.8 : 0.3))),
          ],
        ),
      ),
    );
  }

  void _showToc() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _TocSheet(
          book: _book,
          current: _index,
          onPick: (i) {
            Navigator.pop(context);
            _goTo(i);
          }),
    );
  }

  void _showSettings() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const ReaderSettingsSheet(),
    );
  }
}

class _TocSheet extends StatelessWidget {
  final BookMeta book;
  final int current;
  final ValueChanged<int> onPick;
  const _TocSheet(
      {required this.book, required this.current, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<AppState>().theme;
    return Container(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.6),
      decoration: BoxDecoration(
        color: theme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                  color: theme.line, borderRadius: BorderRadius.circular(2))),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text('目录（${book.chapters.length}）',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: theme.ink)),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: book.chapters.length,
              itemBuilder: (context, i) {
                final active = i == current;
                return ListTile(
                  dense: true,
                  title: Text(book.chapters[i].title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 14,
                          color: active ? theme.ink : theme.sub,
                          fontWeight:
                              active ? FontWeight.w700 : FontWeight.w400)),
                  onTap: () => onPick(i),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class ReaderSettingsSheet extends StatelessWidget {
  const ReaderSettingsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = state.theme;
    return Container(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      decoration: BoxDecoration(
        color: theme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                  child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                          color: theme.line,
                          borderRadius: BorderRadius.circular(2)))),
              const SizedBox(height: 16),
              Text('阅读设置',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: theme.ink)),
              const SizedBox(height: 14),
              _s(
                  context,
                  '字号',
                  state.readerFontSize,
                  12,
                  30,
                  (v) => state.setReader(fontSize: v),
                  '${state.readerFontSize.round()}'),
              _s(
                  context,
                  '行距',
                  state.readerLineHeight,
                  1.2,
                  2.6,
                  (v) => state.setReader(lineHeight: v),
                  state.readerLineHeight.toStringAsFixed(1)),
              _s(
                  context,
                  '段间距',
                  state.readerParaSpacing,
                  0,
                  40,
                  (v) => state.setReader(paraSpacing: v),
                  '${state.readerParaSpacing.round()}'),
              const SizedBox(height: 14),
              Text('主题',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: theme.sub)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in AppTheme.all)
                    _themeChip(context, t, state.theme.id == t.id,
                        () => state.setTheme(t.id)),
                ],
              ),
              const SizedBox(height: 16),
              Text('壁纸',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: theme.sub)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickWallpaper(context, state),
                      icon: const Icon(Icons.image_outlined, size: 18),
                      label: Text(state.wallpaperEnabled ? '更换壁纸' : '选择壁纸'),
                    ),
                  ),
                  if (state.wallpaperEnabled) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: state.clearWallpaper,
                      icon: const Icon(Icons.delete_outline, size: 20),
                    ),
                  ],
                ],
              ),
              if (state.wallpaperEnabled) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final f in WallpaperFit.values)
                      _fitChip(
                          context,
                          wallpaperFitLabel(f),
                          state.wallpaperFit == f,
                          () => state.setWallpaperOptions(fit: f)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text('磨砂模糊',
                        style: TextStyle(fontSize: 13, color: theme.sub)),
                    Expanded(
                      child: Slider(
                        value: state.wallpaperBlur,
                        min: 0,
                        max: 30,
                        divisions: 30,
                        onChanged: (v) => state.setWallpaperOptions(blur: v),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _s(BuildContext context, String label, double value, double min,
      double max, ValueChanged<double> onChanged, String display) {
    final theme = context.watch<AppState>().theme;
    return Row(
      children: [
        SizedBox(
            width: 52,
            child:
                Text(label, style: TextStyle(fontSize: 13, color: theme.ink))),
        Expanded(
            child:
                Slider(value: value, min: min, max: max, onChanged: onChanged)),
        SizedBox(
            width: 30,
            child: Text(display,
                textAlign: TextAlign.right,
                style: TextStyle(fontSize: 12, color: theme.sub))),
      ],
    );
  }

  Widget _themeChip(
      BuildContext context, AppTheme t, bool active, VoidCallback onTap) {
    final theme = context.watch<AppState>().theme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? theme.ink : theme.line,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(t.name,
            style: TextStyle(
                fontSize: 12.5, color: active ? theme.surface : theme.ink)),
      ),
    );
  }

  Widget _fitChip(
      BuildContext context, String label, bool active, VoidCallback onTap) {
    final theme = context.watch<AppState>().theme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? theme.ink : theme.line,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 12, color: active ? theme.surface : theme.ink)),
      ),
    );
  }

  Future<void> _pickWallpaper(BuildContext context, AppState state) async {
    try {
      final res = await FilePicker.platform.pickFiles(type: FileType.image);
      if (res == null || res.files.isEmpty || res.files.first.path == null)
        return;
      await state.setWallpaper(res.files.first.path!);
    } catch (_) {}
  }
}
