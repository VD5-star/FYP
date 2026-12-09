import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

const Color logoGround = Color(0xFF1F2427);

class Logo extends StatefulWidget {
  const Logo({super.key, this.size = 120, this.alive = true});

  final double size;
  final bool alive;

  @override
  State<Logo> createState() => _LogoState();
}

class _LogoState extends State<Logo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void initState() {
    super.initState();
    if (widget.alive && !Platform.environment.containsKey('FLUTTER_TEST')) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.size,
    height: widget.size,
    child: RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (BuildContext context, Widget? _) =>
            CustomPaint(painter: LogoPainter(phase: _c.value)),
      ),
    ),
  );
}

class LogoPainter extends CustomPainter {
  const LogoPainter({this.phase = 0.3, this.ground = false, this.inset = 0});

  final double phase;
  final bool ground;
  final double inset;

  static const Color _a = Color(0xFF74C69D);
  static const Color _b = Color(0xFF4FB3D9);
  static const Color _glow = Color(0xFFCFF7E4);
  static const Color _deep = Color(0xFF1B3B33);

  static Path brain() {
    Path oval(double l, double t, double r, double b) =>
        Path()..addOval(Rect.fromLTRB(l, t, r, b));
    Path half = oval(200, 300, 500, 600);
    for (final Path p in <Path>[
      oval(290, 210, 505, 470),
      oval(170, 420, 470, 690),
      oval(330, 560, 505, 740),
    ]) {
      half = Path.combine(ui.PathOperation.union, half, p);
    }
    final Path mirror = half.transform(
      (Matrix4.identity()
            ..translateByDouble(1000, 0, 0, 1)
            ..scaleByDouble(-1, 1, 1, 1))
          .storage,
    );
    return Path.combine(ui.PathOperation.union, half, mirror);
  }

  static const List<List<Offset>> _traces = <List<Offset>>[
    <Offset>[Offset(520, 300), Offset(600, 300), Offset(650, 250), Offset(700, 250)],
    <Offset>[Offset(520, 380), Offset(640, 380), Offset(700, 320), Offset(760, 320)],
    <Offset>[Offset(520, 460), Offset(590, 460), Offset(630, 500), Offset(790, 500)],
    <Offset>[Offset(520, 540), Offset(680, 540), Offset(720, 580), Offset(770, 580)],
    <Offset>[Offset(520, 620), Offset(600, 620), Offset(650, 670), Offset(700, 670)],
    <Offset>[Offset(600, 300), Offset(600, 262)],
    <Offset>[Offset(680, 540), Offset(680, 450), Offset(740, 420)],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (ground) canvas.drawRect(Offset.zero & size, Paint()..color = logoGround);
    final double s = size.shortestSide / 1000 * (1 - inset * 2);
    canvas.save();
    canvas.translate((size.width - 1000 * s) / 2, (size.height - 1000 * s) / 2);
    canvas.scale(s);
    final Path shape = brain();
    final double beat = 0.5 + 0.5 * math.sin(phase * math.pi * 2);
    final Shader grad = ui.Gradient.linear(
      const Offset(180, 200),
      const Offset(820, 760),
      const <Color>[_a, _b],
    );
    canvas.drawPath(
      shape,
      Paint()
        ..color = _a.withValues(alpha: 0.25 + 0.2 * beat)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 40),
    );
    canvas.drawPath(shape, Paint()..color = _deep.withValues(alpha: 0.9));
    canvas.save();
    canvas.clipPath(shape);
    canvas.clipRect(const Rect.fromLTRB(0, 0, 492, 1000));
    final Paint fold = Paint()
      ..shader = grad
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round;
    for (final Path f in <Path>[
      Path()
        ..moveTo(300, 290)
        ..cubicTo(360, 250, 420, 330, 470, 280),
      Path()
        ..moveTo(230, 400)
        ..cubicTo(300, 350, 330, 450, 400, 400)
        ..cubicTo(440, 370, 470, 420, 480, 390),
      Path()
        ..moveTo(220, 520)
        ..cubicTo(280, 480, 330, 570, 390, 520)
        ..cubicTo(430, 490, 460, 540, 480, 520),
      Path()
        ..moveTo(240, 630)
        ..cubicTo(300, 590, 340, 680, 420, 640),
      Path()
        ..moveTo(360, 700)
        ..cubicTo(400, 680, 440, 720, 480, 700),
    ]) {
      canvas.drawPath(f, fold);
    }
    canvas.restore();
    canvas.save();
    canvas.clipPath(shape);
    final Paint trace = Paint()
      ..shader = grad
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final Paint node = Paint()..shader = grad;
    final Paint spark = Paint()..color = _glow;
    for (int i = 0; i < _traces.length; i++) {
      final List<Offset> pts = _traces[i];
      final Path p = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final Offset o in pts.skip(1)) {
        p.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(p, trace);
      canvas.drawCircle(pts.last, 22, node);
      canvas.drawCircle(pts.last, 10, Paint()..color = _deep);
      for (final ui.PathMetric m in p.computeMetrics()) {
        final double t = (phase + i * 0.17) % 1.0;
        final ui.Tangent? at = m.getTangentForOffset(m.length * t);
        if (at != null) {
          canvas.drawCircle(
            at.position,
            11,
            Paint()
              ..color = _glow.withValues(alpha: 0.5)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
          );
          canvas.drawCircle(at.position, 6, spark);
        }
      }
    }
    canvas.restore();
    canvas.drawPath(
      shape,
      Paint()
        ..shader = grad
        ..style = PaintingStyle.stroke
        ..strokeWidth = 22,
    );
    canvas.drawLine(
      const Offset(500, 250),
      const Offset(500, 735),
      Paint()
        ..color = _glow.withValues(alpha: 0.85)
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      const Offset(500, 480),
      18 + 6 * beat,
      Paint()
        ..color = _glow.withValues(alpha: 0.6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.drawCircle(const Offset(500, 480), 12, spark);
    canvas.restore();
  }

  @override
  bool shouldRepaint(LogoPainter old) =>
      old.phase != phase || old.ground != ground || old.inset != inset;
}
