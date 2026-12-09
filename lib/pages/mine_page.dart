import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/app_theme.dart';
import '../widgets/common.dart';
import 'source_manager_page.dart';

class MinePage extends StatelessWidget {
  const MinePage({super.key});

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
            Row(
              children: [
                const AppLogo(size: 46),
                const SizedBox(width: 12),
                Text('我的',
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: theme.ink)),
              ],
            ),
            const SizedBox(height: 24),
            const SectionHeader(eyebrow: 'APPEARANCE', title: '主题'),
            const SizedBox(height: 16),
            _ThemeGrid(selected: theme.id, onSelect: state.setTheme),
            const SizedBox(height: 28),
            const SectionHeader(eyebrow: 'WALLPAPER'),
            const SizedBox(height: 14),
            _WallpaperCard(state: state),
            const SizedBox(height: 28),
            const SectionHeader(eyebrow: 'READER'),
            const SizedBox(height: 14),
            _ReaderDefaults(state: state),
            const SizedBox(height: 28),
            const SectionHeader(eyebrow: 'SOURCES'),
            const SizedBox(height: 14),
            _SettingTile(
              icon: Icons.tune_rounded,
              title: '书源管理',
              subtitle: '启用 / 禁用 / 自定义规则源',
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SourceManagerPage())),
            ),
            if (state.lastDiag != null) ...[
              const SizedBox(height: 12),
              _DiagTile(state: state),
            ],
            const SizedBox(height: 28),
            const SectionHeader(eyebrow: 'ABOUT'),
            const SizedBox(height: 14),
            Text('星穹文库 v1.0.6\n多书源小说阅读器 · UI 风格参考 Wenku8_Flutter',
                style:
                    TextStyle(fontSize: 12.5, color: theme.sub, height: 1.6)),
            const SizedBox(height: 10),
            Text('本应用仅供学习与个人使用，不提供任何内容；\n内置书源仅为技术示例，内容版权归原作者所有，请支持正版。',
                style: TextStyle(
                    fontSize: 11,
                    color: theme.sub.withOpacity(0.7),
                    height: 1.5)),
          ],
        ),
      ),
    );
  }
}

class _ThemeGrid extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelect;
  const _ThemeGrid({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final t in AppTheme.all)
          GestureDetector(
            onTap: () => onSelect(t.id),
            child: Container(
              width: 118,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: t.scaffoldBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: selected == t.id ? c : t.line,
                    width: selected == t.id ? 2 : 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                              color: t.readerBg, shape: BoxShape.circle)),
                      const SizedBox(width: 6),
                      Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                              color: t.readerInk, shape: BoxShape.circle)),
                      const SizedBox(width: 6),
                      Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                              color: t.line, shape: BoxShape.circle)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(t.name,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: t.ink)),
                  const SizedBox(height: 2),
                  Text(t.tagline,
                      style: TextStyle(fontSize: 10.5, color: t.sub)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _WallpaperCard extends StatelessWidget {
  final AppState state;
  const _WallpaperCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SettingTile(
          icon: Icons.image_outlined,
          title: state.wallpaperEnabled ? '自定义壁纸（已启用）' : '选择自定义壁纸',
          subtitle: state.wallpaperEnabled ? '点击更换 / 关闭' : '支持裁切、填充、拉伸等模式',
          onTap: _pick,
        ),
        if (state.wallpaperEnabled) ...[
          const SizedBox(height: 8),
          Text('显示模式',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c.withOpacity(0.7))),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in WallpaperFit.values)
                _chip(context, wallpaperFitLabel(f), state.wallpaperFit == f,
                    () => state.setWallpaperOptions(fit: f)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text('磨砂模糊',
                  style: TextStyle(fontSize: 13, color: c.withOpacity(0.8))),
              Expanded(
                child: Slider(
                  value: state.wallpaperBlur,
                  min: 0,
                  max: 30,
                  divisions: 30,
                  label: state.wallpaperBlur.round().toString(),
                  onChanged: (v) => state.setWallpaperOptions(blur: v),
                ),
              ),
              Text(state.wallpaperBlur.round().toString(),
                  style: TextStyle(fontSize: 12, color: c.withOpacity(0.5))),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: state.clearWallpaper,
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('关闭自定义壁纸'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _chip(
      BuildContext context, String label, bool active, VoidCallback onTap) {
    final c = Theme.of(context).colorScheme.onSurface;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? c : c.withOpacity(0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: active ? c : c.withOpacity(0.15)),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 12,
                color: active
                    ? Theme.of(context).colorScheme.surface
                    : c.withOpacity(0.8))),
      ),
    );
  }

  Future<void> _pick() async {
    try {
      final res = await FilePicker.platform.pickFiles(type: FileType.image);
      if (res == null || res.files.isEmpty || res.files.first.path == null)
        return;
      await state.setWallpaper(res.files.first.path!);
    } catch (_) {}
  }
}

class _ReaderDefaults extends StatelessWidget {
  final AppState state;
  const _ReaderDefaults({required this.state});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _slider(
            context,
            '字号',
            state.readerFontSize,
            12,
            30,
            (v) => state.setReader(fontSize: v),
            '${state.readerFontSize.round()}'),
        _slider(
            context,
            '行距',
            state.readerLineHeight,
            1.2,
            2.6,
            (v) => state.setReader(lineHeight: v),
            state.readerLineHeight.toStringAsFixed(1)),
        _slider(
            context,
            '段间距',
            state.readerParaSpacing,
            0,
            40,
            (v) => state.setReader(paraSpacing: v),
            '${state.readerParaSpacing.round()}'),
      ],
    );
  }

  Widget _slider(BuildContext context, String label, double value, double min,
      double max, ValueChanged<double> onChanged, String display) {
    final c = Theme.of(context).colorScheme.onSurface;
    return Row(
      children: [
        SizedBox(
            width: 52,
            child: Text(label,
                style: TextStyle(fontSize: 13, color: c.withOpacity(0.8)))),
        Expanded(
            child:
                Slider(value: value, min: min, max: max, onChanged: onChanged)),
        SizedBox(
            width: 30,
            child: Text(display,
                textAlign: TextAlign.right,
                style: TextStyle(fontSize: 12, color: c.withOpacity(0.5)))),
      ],
    );
  }
}

class _SettingTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _SettingTile(
      {required this.icon,
      required this.title,
      required this.subtitle,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface;
    return Material(
      color: c.withOpacity(0.04),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(icon, size: 22, color: c),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: c)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style:
                            TextStyle(fontSize: 12, color: c.withOpacity(0.5))),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: c.withOpacity(0.35)),
            ],
          ),
        ),
      ),
    );
  }
}

/// 诊断信息卡片：App 内部捕获到运行时报错时出现，用于把真实异常反馈给开发者。
class _DiagTile extends StatelessWidget {
  final AppState state;
  const _DiagTile({required this.state});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: const Color(0xFFB4553F).withOpacity(0.08),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => _show(context),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFB4553F).withOpacity(0.4)),
          ),
          child: Row(
            children: [
              const Icon(Icons.bug_report_rounded,
                  size: 22, color: Color(0xFFB4553F)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('诊断信息',
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFB4553F))),
                    const SizedBox(height: 2),
                    Text('App 捕获到报错，点开复制后发给开发者',
                        style: TextStyle(
                            fontSize: 12, color: c.onSurface.withOpacity(0.5))),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  color: c.onSurface.withOpacity(0.35)),
            ],
          ),
        ),
      ),
    );
  }

  void _show(BuildContext context) {
    final diag = state.lastDiag ?? '';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('诊断信息'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(diag,
                style: const TextStyle(fontSize: 12, height: 1.4)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: diag));
              if (context.mounted) Navigator.pop(context);
              state.clearDiag();
            },
            child: const Text('复制并清除'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }
}
