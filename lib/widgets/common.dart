import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

/// 底部导航胶囊 / 玻璃卡片使用的磨砂效果容器。
class GlassCard extends StatelessWidget {
  final Widget child;
  final double radius;
  final double blur;
  final Color? tint;
  final EdgeInsetsGeometry padding;
  final double opacity;
  const GlassCard({
    super.key,
    required this.child,
    this.radius = 22,
    this.blur = 18,
    this.tint,
    this.padding = const EdgeInsets.all(14),
    this.opacity = 0.55,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = tint ?? theme.colorScheme.surface;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: t.withOpacity(opacity),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
                color: theme.colorScheme.outlineVariant.withOpacity(0.5)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// 参考项目的英文章节眉题 + 横线。
class SectionHeader extends StatelessWidget {
  final String eyebrow;
  final String? title;
  final Color? color;
  const SectionHeader(
      {super.key, required this.eyebrow, this.title, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.onSurface;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Text(
              eyebrow,
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 2.2,
                fontWeight: FontWeight.w600,
                color: c.withOpacity(0.72),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(height: 1, color: c.withOpacity(0.18)),
            ),
          ],
        ),
        if (title != null) ...[
          const SizedBox(height: 8),
          Text(title!,
              style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: c,
                  height: 1.1)),
        ],
      ],
    );
  }
}

/// 骨架屏占位。
class Skeleton extends StatefulWidget {
  final double width;
  final double height;
  final double radius;
  const Skeleton(
      {super.key,
      this.width = double.infinity,
      this.height = 16,
      this.radius = 8});

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.onSurface.withOpacity(0.06);
    final lit = Theme.of(context).colorScheme.onSurface.withOpacity(0.13);
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: Color.lerp(
              base, lit, 0.5 + 0.5 * math.sin(_c.value * math.pi * 2)),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

/// 封面：网络图 + 占位回退。
class BookCover extends StatelessWidget {
  final String? url;
  final double width;
  final double height;
  final double radius;
  const BookCover(
      {super.key,
      this.url,
      required this.width,
      required this.height,
      this.radius = 12});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fallback = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: scheme.onSurface.withOpacity(0.05),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Icon(Icons.auto_stories_rounded,
          color: scheme.onSurface.withOpacity(0.35), size: width * 0.4),
    );
    if (url == null || url!.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.network(
        url!,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
        loadingBuilder: (c, child, progress) =>
            progress == null ? child : fallback,
      ),
    );
  }
}

/// 参考项目风格的等距书本空状态插画。
class EmptyBooks extends StatelessWidget {
  final String message;
  const EmptyBooks({super.key, this.message = '这里还空着'});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 200,
          height: 150,
          child: CustomPaint(painter: _IsoBooksPainter(color: c)),
        ),
        const SizedBox(height: 18),
        Text(message,
            style: TextStyle(color: c.withOpacity(0.45), fontSize: 14)),
      ],
    );
  }
}

class _IsoBooksPainter extends CustomPainter {
  final Color color;
  _IsoBooksPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    void book(Offset o, double w, double h, double d, Color col) {
      final p = Paint()
        ..color = col
        ..style = PaintingStyle.fill;
      // 顶面
      final top = Path()
        ..moveTo(o.dx, o.dy)
        ..lineTo(o.dx + w, o.dy)
        ..lineTo(o.dx + w + d, o.dy - d)
        ..lineTo(o.dx + d, o.dy - d)
        ..close();
      canvas.drawPath(top, p);
      // 侧面
      final side = Paint()..color = Color.lerp(col, Colors.black, 0.22)!;
      final sp = Path()
        ..moveTo(o.dx + w, o.dy)
        ..lineTo(o.dx + w + d, o.dy - d)
        ..lineTo(o.dx + w + d, o.dy - d + h)
        ..lineTo(o.dx + w, o.dy + h)
        ..close();
      canvas.drawPath(sp, side);
      // 正面
      final fp = Path()
        ..moveTo(o.dx, o.dy)
        ..lineTo(o.dx + w, o.dy)
        ..lineTo(o.dx + w, o.dy + h)
        ..lineTo(o.dx, o.dy + h)
        ..close();
      canvas.drawPath(fp, p);
    }

    final c = color;
    final base = Offset(size.width * 0.28, size.height * 0.42);
    book(base, 84, 10, 22, c.withOpacity(0.25));
    book(base.translate(6, -12), 84, 12, 22, c.withOpacity(0.4));
    book(base.translate(12, -24), 84, 14, 22, c.withOpacity(0.6));
    book(base.translate(30, -34), 22, 40, 10, c.withOpacity(0.85));
  }

  @override
  bool shouldRepaint(covariant _IsoBooksPainter old) => old.color != color;
}

/// 淡淡的网格背景（参考项目底纹）。
class GridBackdrop extends StatelessWidget {
  final Widget child;
  const GridBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _GridPainter(Theme.of(context).colorScheme.onSurface),
      child: child,
    );
  }
}

class _GridPainter extends CustomPainter {
  final Color color;
  _GridPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withOpacity(0.035)
      ..strokeWidth = 0.7;
    const step = 32.0;
    for (var x = 0.0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter old) => old.color != color;
}

/// 占位应用 Logo（用户提供正式图标后可替换 assets/icon/app_logo.png）。
class AppLogo extends StatelessWidget {
  final double size;
  final bool rounded;
  const AppLogo({super.key, this.size = 40, this.rounded = true});

  @override
  Widget build(BuildContext context) {
    Widget img;
    try {
      img = Image.asset('assets/icon/app_logo.png',
          width: size, height: size, fit: BoxFit.cover);
    } catch (_) {
      img = _FallbackLogo(size: size);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(rounded ? size * 0.28 : 0),
      child: img,
    );
  }
}

class _FallbackLogo extends StatelessWidget {
  final double size;
  const _FallbackLogo({required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      color: const Color(0xFF171614),
      child:
          const Icon(Icons.auto_stories_rounded, color: Colors.white, size: 22),
    );
  }
}
