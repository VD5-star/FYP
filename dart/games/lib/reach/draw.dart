import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/paint.dart';
import '../core/ui.dart';
import 'engine.dart';
import 'logic.dart';
import 'targets.dart';
import 'view.dart';

const Look reachLook = Look(
  top: Color(0xFF283033),
  bottom: Color(0xFF1F2427),
  accent: Color(0xFF74C69D),
  onAccent: Color(0xFF15241C),
  text: Color(0xFFF1F4F2),
  dim: Color(0xFFC4CCC8),
  faint: Color(0xFF8B9892),
  sheet: Color(0xFF283033),
);

const Color colorBody = Color(0xFFEBEBEB);
const Color colorShadow = Color(0xFF000000);
const Color colorEnding = Color(0xFF7878FF);

const Map<String, Color> bandColors = <String, Color>{
  near: Color(0xFF78DC78),
  far: Color(0xFFF0C85A),
  veryFar: Color(0xFF78A0FF),
  bonus: Color(0xFFFF96FF),
};

const double flashSeconds = 0.35;

void drawTargets(
  Canvas canvas,
  List<Target> targets,
  double now, {
  double fade = 1.0,
  Color? override,
}) {
  for (final Target target in targets) {
    final Color colour = override ?? bandColors[target.band] ?? colorBody;
    final double r = target.currentRadius(now) * fade;
    if (r < 2) continue;
    final double life = target.life(now);
    final Rect box = Rect.fromCenter(
      center: Offset(target.x, target.y),
      width: r * 2,
      height: r * 2,
    );
    final double alpha = 0.78 * fade * (0.45 + 0.55 * life);
    canvas.drawRect(box, Paint()..color = colour.withValues(alpha: alpha));
    canvas.drawRect(
      box,
      Paint()
        ..color = colorShadow
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );
    canvas.drawRect(
      box,
      Paint()
        ..color = colour
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    final String label = target.isBonus
        ? '+${bonusSeconds.toInt()}s'
        : '${target.points}';
    final double size = math.max(14.0, r * 0.62);
    textCentre(
      canvas,
      label,
      target.x,
      target.y,
      size,
      colorShadow.withValues(alpha: fade),
      bold: true,
    );
  }
}

void drawBurst(Canvas canvas, ReachLogic logic, double now) {
  final List<double>? b = logic.burst;
  if (b == null) return;
  final double age = now - logic.burstAt;
  if (age < 0 || age > flashSeconds) return;
  final double k = age / flashSeconds;
  final Color colour = bandColors[logic.burstBand] ?? colorBody;
  canvas.drawCircle(
    Offset(b[0], b[1]),
    b[2] * (1.0 + 0.8 * k),
    Paint()
      ..color = colour.withValues(alpha: 1.0 - k)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.0 * (1.0 - k) + 1.0,
  );
}

void drawHud(Canvas canvas, Size size, ReachEngine engine, double now) {
  if (size.width < size.height) {
    drawSideHud(canvas, size, engine, now);
    return;
  }
  textAt(
    canvas,
    '${engine.state.score}',
    20,
    16,
    30,
    reachLook.text,
    bold: true,
  );
  if (engine.mode != timed) return;
  final double left = engine.remaining(now);
  final Color colour = left <= 10.0 ? const Color(0xFFFFB86B) : reachLook.text;
  textCentre(
    canvas,
    clockText(left + 0.999),
    size.width / 2,
    34,
    28,
    colour,
    bold: true,
  );
  final double frac = (left / math.max(engine.totalTime(), 1e-6)).clamp(
    0.0,
    1.0,
  );
  final double bw = size.width * 0.40;
  final double bx = (size.width - bw) / 2;
  final RRect track = RRect.fromRectAndRadius(
    Rect.fromLTWH(bx, 60, bw, 6),
    const Radius.circular(3),
  );
  canvas.drawRRect(track, Paint()..color = const Color(0x40FFFFFF));
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(bx, 60, bw * frac, 6),
      const Radius.circular(3),
    ),
    Paint()..color = colour,
  );
}

void drawSideHud(Canvas canvas, Size size, ReachEngine engine, double now) {
  final double cx = size.width / 2;
  textCentre(
    canvas,
    '${engine.state.score}',
    cx,
    104,
    34,
    reachLook.text,
    bold: true,
  );
  textCentre(canvas, 'score', cx, 132, 13, reachLook.faint);
  if (engine.mode != timed) return;
  final double left = engine.remaining(now);
  final Color colour = left <= 10.0 ? const Color(0xFFFFB86B) : reachLook.text;
  final double y = math.max(200.0, size.height - 70);
  textCentre(canvas, clockText(left + 0.999), cx, y, 28, colour, bold: true);
  final double frac = (left / math.max(engine.totalTime(), 1e-6)).clamp(
    0.0,
    1.0,
  );
  final double bw = size.width - 36;
  final double bx = 18;
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(bx, y + 26, bw, 6),
      const Radius.circular(3),
    ),
    Paint()..color = const Color(0x40FFFFFF),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(bx, y + 26, bw * frac, 6),
      const Radius.circular(3),
    ),
    Paint()..color = colour,
  );
}

class ReachPainter extends CustomPainter {
  ReachPainter({required this.logic, required this.repaint})
    : super(repaint: repaint);

  final ReachLogic logic;
  final Listenable repaint;

  @override
  void paint(Canvas canvas, Size size) {
    final double now = logic.now;
    final double top = logic.top;
    final ViewMap? v = logic.view;
    final Rect play = v == null
        ? Rect.fromLTWH(0, top, size.width, size.height - top)
        : Rect.fromLTWH(v.left, v.upper, v.playW, v.playH);
    canvas.save();
    canvas.translate(play.left, play.top);
    if (logic.inMenu) {
      canvas.restore();
      return;
    }
    final ReachEngine engine = logic.engine;
    final String phase = engine.state.phase;
    if (phase == ending) {
      drawTargets(
        canvas,
        engine.targets,
        now,
        fade: 1.0 - engine.endingProgress(now),
        override: colorEnding,
      );
    } else if (phase == running) {
      drawTargets(canvas, engine.targets, now);
      drawBurst(canvas, logic, now);
    }
    canvas.restore();
    if (logic.wide) {
      final Rect bar = Rect.fromLTWH(
        size.width - sideWidth,
        0,
        sideWidth,
        size.height,
      );
      canvas.drawRect(bar, Paint()..color = reachLook.sheet);
      if (phase != finished) {
        canvas.save();
        canvas.translate(bar.left, 0);
        drawHud(canvas, bar.size, engine, now);
        canvas.restore();
      }
      return;
    }
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, top),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0x99000000), Color(0x00000000)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, top)),
    );
    if (phase != finished) drawHud(canvas, size, engine, now);
  }

  @override
  bool shouldRepaint(covariant ReachPainter old) => true;
}
