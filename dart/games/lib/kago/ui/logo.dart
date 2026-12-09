import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

const Color logoGround = Color(0xFF1F2427);

class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 120, this.ground = false});

  final double size;
  final bool ground;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(painter: LogoPainter(ground: ground)),
  );
}

class LogoPainter extends CustomPainter {
  const LogoPainter({this.ground = false, this.inset = 0});

  final bool ground;
  final double inset;

  static const Color _goldHi = Color(0xFFF4DE9C);
  static const Color _gold = Color(0xFFD9B45A);
  static const Color _goldLo = Color(0xFF9C7A2E);
  static const Color _snake = Color(0xFF74C69D);
  static const Color _snakeLo = Color(0xFF2F7D5B);
  static const Color _glow = Color(0xFFB8F2D4);
  static const Color _heart = Color(0xFFE5737A);
  static const Color _heartLo = Color(0xFFB4473A);

  @override
  void paint(Canvas canvas, Size size) {
    if (ground) {
      canvas.drawRect(Offset.zero & size, Paint()..color = logoGround);
    }
    final double s = size.shortestSide / 1000 * (1 - inset * 2);
    canvas.save();
    canvas.translate(
      (size.width - 1000 * s) / 2,
      (size.height - 1000 * s) / 2,
    );
    canvas.scale(s);
    _cup(canvas);
    _heartShape(canvas);
    _coil(canvas);
    canvas.restore();
  }

  Shader _goldShader(Rect r) => ui.Gradient.linear(
    r.topLeft,
    r.topRight,
    const <Color>[_goldLo, _goldHi, _gold, _goldLo],
    const <double>[0, 0.35, 0.65, 1],
  );

  void _cup(Canvas c) {
    final Path bowl = Path()
      ..moveTo(300, 470)
      ..cubicTo(300, 640, 400, 700, 482, 712)
      ..lineTo(518, 712)
      ..cubicTo(600, 700, 700, 640, 700, 470)
      ..close();
    final Path stem = Path()
      ..moveTo(482, 712)
      ..cubicTo(470, 760, 488, 800, 486, 860)
      ..lineTo(514, 860)
      ..cubicTo(512, 800, 530, 760, 518, 712)
      ..close();
    final Path foot = Path()
      ..moveTo(486, 858)
      ..cubicTo(440, 880, 380, 890, 360, 910)
      ..lineTo(640, 910)
      ..cubicTo(620, 890, 560, 880, 514, 858)
      ..close();
    final Paint gold = Paint()..shader = _goldShader(const Rect.fromLTWH(300, 400, 400, 520));
    c.drawPath(foot, gold);
    c.drawPath(stem, gold);
    c.drawPath(bowl, gold);
    c.drawOval(
      const Rect.fromLTWH(296, 446, 408, 52),
      Paint()..shader = _goldShader(const Rect.fromLTWH(296, 446, 408, 52)),
    );
    c.drawOval(
      const Rect.fromLTWH(312, 456, 376, 34),
      Paint()..color = const Color(0xFF5B4718),
    );
    c.drawOval(
      const Rect.fromLTWH(352, 908, 296, 20),
      Paint()..shader = _goldShader(const Rect.fromLTWH(352, 908, 296, 20)),
    );
    final Paint shine = Paint()
      ..color = const Color(0x55FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    c.drawPath(
      Path()
        ..moveTo(340, 520)
        ..cubicTo(345, 590, 380, 640, 425, 668),
      shine,
    );
    final Paint jewel = Paint()..color = _snake;
    c.drawCircle(const Offset(500, 610), 16, jewel);
    c.drawCircle(const Offset(500, 610), 7, Paint()..color = _glow);
  }

  void _heartShape(Canvas c) {
    final Path h = Path()
      ..moveTo(500, 470)
      ..cubicTo(420, 410, 380, 350, 400, 300)
      ..cubicTo(420, 250, 485, 250, 500, 300)
      ..cubicTo(515, 250, 580, 250, 600, 300)
      ..cubicTo(620, 350, 580, 410, 500, 470)
      ..close();
    c.drawPath(
      h,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(470, 310),
          200,
          const <Color>[Color(0xFFF7A7AA), _heart, _heartLo],
          const <double>[0, 0.5, 1],
        ),
    );
    final Paint pulse = Paint()
      ..color = const Color(0xFFFFF1F1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    c.drawPath(
      Path()
        ..moveTo(418, 345)
        ..lineTo(462, 345)
        ..lineTo(480, 312)
        ..lineTo(503, 382)
        ..lineTo(522, 330)
        ..lineTo(536, 345)
        ..lineTo(582, 345),
      pulse,
    );
  }

  Path _body() => Path()
    ..moveTo(600, 880)
    ..cubicTo(420, 860, 400, 820, 500, 790)
    ..cubicTo(610, 760, 600, 735, 500, 720)
    ..cubicTo(330, 700, 250, 620, 290, 520)
    ..cubicTo(320, 440, 300, 360, 340, 270)
    ..cubicTo(380, 180, 500, 170, 560, 200)
    ..cubicTo(640, 240, 690, 300, 660, 390)
    ..cubicTo(645, 430, 620, 440, 600, 430);

  void _coil(Canvas c) {
    final Path body = _body();
    c.drawPath(
      body,
      Paint()
        ..color = const Color(0x6674C69D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 58
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    c.drawPath(
      body,
      Paint()
        ..color = _snakeLo
        ..style = PaintingStyle.stroke
        ..strokeWidth = 40
        ..strokeCap = StrokeCap.round,
    );
    c.drawPath(
      body,
      Paint()
        ..color = _snake
        ..style = PaintingStyle.stroke
        ..strokeWidth = 28
        ..strokeCap = StrokeCap.round,
    );
    final Paint trace = Paint()
      ..color = _glow
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    final Paint node = Paint()..color = _glow;
    for (final ui.PathMetric m in body.computeMetrics()) {
      for (double d = 30; d < m.length - 40; d += 46) {
        final ui.Tangent? t = m.getTangentForOffset(d);
        if (t == null) continue;
        final Offset n = Offset(-t.vector.dy, t.vector.dx);
        final double side = (d ~/ 46).isEven ? 1 : -1;
        final Offset a = t.position + n * (6 * side);
        final Offset b = t.position + n * (10 * side) + t.vector * 14;
        c.drawLine(a, b, trace);
        c.drawCircle(b, 4.5, node);
      }
      final ui.Tangent? end = m.getTangentForOffset(m.length);
      if (end != null) _head(c, end);
    }
  }

  void _head(Canvas c, ui.Tangent t) {
    final double a = math.atan2(t.vector.dy, t.vector.dx);
    c.save();
    c.translate(t.position.dx, t.position.dy);
    c.rotate(a);
    final Path head = Path()
      ..moveTo(-18, -22)
      ..cubicTo(20, -30, 52, -14, 56, 0)
      ..cubicTo(52, 14, 20, 30, -18, 22)
      ..close();
    c.drawPath(head, Paint()..color = _snakeLo);
    c.drawPath(
      head,
      Paint()
        ..color = _snake
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );
    c.drawCircle(const Offset(26, -10), 6, Paint()..color = _glow);
    c.drawCircle(const Offset(26, 10), 6, Paint()..color = _glow);
    final Paint tongue = Paint()
      ..color = _heart
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    c.drawPath(
      Path()
        ..moveTo(56, 0)
        ..lineTo(78, 0)
        ..moveTo(78, 0)
        ..lineTo(88, -8)
        ..moveTo(78, 0)
        ..lineTo(88, 8),
      tongue,
    );
    c.restore();
  }

  @override
  bool shouldRepaint(LogoPainter old) => old.ground != ground || old.inset != inset;
}
