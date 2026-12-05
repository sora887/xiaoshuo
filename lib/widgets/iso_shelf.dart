import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 等距立体书架插画。
///
/// 几何沿用参考项目（Wenku8_Flutter）的投影参数：书脊朝前、封面按 (depthX, depthY)
/// 斜切，形成等距错觉；中间一本书按「抽出」权重前移并抬起。
class IsoShelf extends StatelessWidget {
  final int books;
  final double width;
  final double height;
  final int crest;
  final List<String>? titles;
  final bool showRail;
  final VoidCallback? onTapBook;
  final int? onTapIndex;

  const IsoShelf({
    super.key,
    this.books = 13,
    this.width = 340,
    this.height = 330,
    this.crest = 6,
    this.titles,
    this.showRail = true,
    this.onTapBook,
    this.onTapIndex,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final surface = scheme.surface;
    final ink = scheme.onSurface;
    // 原版的实体面是不透明的：半透明面互相覆盖会脏，必须先把颜色实化。
    final bodyColor = Color.alphaBlend(ink.withOpacity(0.035), surface);
    final topColor = Color.alphaBlend(ink.withOpacity(0.065), surface);
    final spineColor = Color.alphaBlend(ink.withOpacity(0.018), surface);
    final edgeColor = Color.alphaBlend(ink.withOpacity(0.22), surface);
    return SizedBox(
      width: width,
      height: height,
      child: GestureDetector(
        onTap: onTapBook,
        child: CustomPaint(
          painter: _IsoShelfPainter(
            books: books,
            crest: crest,
            titles: titles,
            showRail: showRail,
            body: bodyColor,
            top: topColor,
            spine: spineColor,
            edge: edgeColor,
            shadow: ink.withOpacity(0.065),
            accent: ink.withOpacity(0.25),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _IsoShelfPainter extends CustomPainter {
  // —— 参考项目的投影参数 ——
  static const double depthX = .66;
  static const double depthY = -.30;

  final int books;
  final int crest;
  final List<String>? titles;
  final bool showRail;
  final Color body;
  final Color top;
  final Color spine;
  final Color edge;
  final Color shadow;
  final Color accent;

  _IsoShelfPainter({
    required this.books,
    required this.crest,
    required this.titles,
    required this.showRail,
    required this.body,
    required this.top,
    required this.spine,
    required this.edge,
    required this.shadow,
    required this.accent,
  });

  double _spineFor(double w) => (w * .043).clamp(14.0, 18.0);
  double _pitchFor(double w) => _spineFor(w) + 11;
  double _coverFor(double w) => (w * .32).clamp(100.0, 128.0);
  double _bodyHeight(double cover) => (cover - 20) * 166 / 118 + 54;

  @override
  void paint(Canvas canvas, Size size) {
    final sy = (size.height / 350).clamp(0.72, 1.0);
    canvas.save();
    canvas.scale(1, sy);
    final w = size.width;
    final spine = _spineFor(w);
    final pitch = _pitchFor(w);
    final cover = _coverFor(w);
    final bh = _bodyHeight(cover);
    final baseY = -cover * depthY + bh * .60 + 12;
    final pullDistance = cover * .84;

    // 与原版一致：封面先画、书脊后画，按固定左右顺序叠放。
    // 后续书脊会遮住前一本书的右侧封面，只留一道窄封面，形成实体档案架。
    final footprint = spine + cover * depthX;
    final startX = (w - footprint) / 2 + pullDistance * depthX - crest * pitch;

    // 每本书下方的柔和投影
    if (showRail) {
      for (var i = 0; i < books; i++) {
        final d = i - crest;
        final railY = d * 2.5 + d * d * .45;
        final origin = Offset(startX + i * pitch, baseY + bh + railY);
        final floor = Path()
          ..addPolygon([
            Offset.zero,
            Offset(spine, 1.4),
            Offset(spine + cover * depthX, 1.4 + cover * depthY),
            Offset(cover * depthX, cover * depthY),
            Offset(cover * depthX - 10, cover * depthY + 10),
            Offset(-10, 10),
          ], true);
        canvas.save();
        canvas.translate(origin.dx, origin.dy);
        canvas.drawPath(
          floor,
          Paint()
            ..color = shadow
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
        canvas.restore();
      }
    }

    for (var i = 0; i < books; i++) {
      final dist = (i - crest).abs();
      final weight = math.exp(-math.pow(dist / 2.15, 2)).toDouble();
      final pull = pullDistance * weight * (1.24 - .24 * weight);
      final lift = weight * weight * (3 - 2 * weight);
      final railY = dist * 2.5 + dist * dist * .45;

      final ox = startX + i * pitch - pull * depthX;
      final oy = baseY - pull * depthY - bh * .60 * lift + railY;

      _drawBook(canvas, Offset(ox, oy), spine, cover, bh, weight);
    }
    canvas.restore();
  }

  void _drawBook(Canvas canvas, Offset origin, double spineW, double cover,
      double bh, double weight) {
    final front = Offset(spineW, spineW * .10);
    final depth = Offset(cover * depthX, cover * depthY);

    final p0 = origin;
    final p1 = origin + front;
    final p2 = origin + front + depth;
    final p3 = origin + depth;

    // 顶面
    final topPath = Path()..addPolygon([p0, p1, p2, p3], true);
    canvas.drawPath(topPath, Paint()..color = top);

    // 封面（斜切的大面）
    final tx = p1.dx;
    final ty = p1.dy;
    final bx = cover * depthX;
    final by = cover * depthY;
    final cp = Path()
      ..moveTo(tx, ty)
      ..lineTo(tx + bx, ty + by)
      ..lineTo(tx + bx, ty + by + bh)
      ..lineTo(tx, ty + bh)
      ..close();
    canvas.drawPath(cp, Paint()..color = body);

    // 书脊
    final sp = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p1.dx + spineW, p1.dy)
      ..lineTo(p1.dx + spineW, p1.dy + bh)
      ..lineTo(p1.dx, p1.dy + bh)
      ..close();
    canvas.drawPath(sp, Paint()..color = spine);

    // 边线
    final stroke = Paint()
      ..color = edge
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    canvas.drawPath(topPath, stroke);
    canvas.drawPath(cp, stroke);
    canvas.drawPath(sp, stroke);

    // 抽出那本：画几道「书页」横线，呼应原版封面
    if (weight > 0.55) {
      final lines = Paint()
        ..color = accent.withOpacity(0.5 * weight)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      final x0 = tx + bx * .22;
      final x1 = tx + bx * .74;
      for (var i = 0; i < 4; i++) {
        final y = ty + bh * (.26 + i * .13);
        canvas.drawLine(Offset(x0, y), Offset(x1, y), lines);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _IsoShelfPainter old) =>
      old.books != books ||
      old.crest != crest ||
      old.body != body ||
      old.top != top ||
      old.spine != spine ||
      old.edge != edge;
}
