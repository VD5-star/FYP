import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/ui.dart';
import 'board.dart';
import 'fx.dart';
import 'logic.dart';
import 'pieces.dart';

const Look jigsawLook = Look(
  top: Color(0xFF283033),
  bottom: Color(0xFF1F2427),
  accent: Color(0xFF74C69D),
  onAccent: Color(0xFF15241C),
  text: Color(0xFFF1F4F2),
  dim: Color(0xFFC4CCC8),
  faint: Color(0xFF8B9892),
  sheet: Color(0xFF283033),
);

const Color trayBg = Color(0x24000000);
const Color frameCol = Color(0x40FFFFFF);
const double ghostMix = 0.30;

class PieceArt {
  const PieceArt(this.image, this.w, this.h);
  final ui.Image image;
  final int w;
  final int h;
}

class JigsawPainter extends CustomPainter {
  JigsawPainter({
    required this.logic,
    required this.pieceArt,
    required this.reference,
    required this.repaint,
  }) : super(repaint: repaint);

  final JigsawLogic logic;
  final List<PieceArt?> pieceArt;
  final ui.Image? reference;
  final Listenable repaint;

  @override
  void paint(Canvas canvas, Size size) {
    final Board? b = logic.board;
    if (b == null) return;
    final double k = logic.scale;
    canvas.save();
    canvas.scale(logic.view / k);

    final Tray t = b.tray;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          t.x.toDouble(),
          t.y.toDouble(),
          t.w.toDouble(),
          t.h.toDouble(),
        ),
        Radius.circular(20 * k),
      ),
      Paint()..color = trayBg,
    );

    final ui.Image? ref = reference;
    if (ref != null) {
      final Rect dst = Rect.fromLTWH(
        b.originX.toDouble(),
        b.originY.toDouble(),
        ref.width.toDouble(),
        ref.height.toDouble(),
      );
      canvas.drawRect(dst, Paint()..color = const Color(0x33000000));
      canvas.drawImageRect(
        ref,
        Rect.fromLTWH(0, 0, ref.width.toDouble(), ref.height.toDouble()),
        dst,
        Paint()
          ..color = Colors.white.withValues(alpha: ghostMix)
          ..filterQuality = FilterQuality.medium,
      );
      canvas.drawRect(
        dst.inflate(k),
        Paint()
          ..color = frameCol
          ..style = PaintingStyle.stroke
          ..strokeWidth = k,
      );
    }

    for (int i = 0; i < b.pieces.length; i++) {
      final Piece p = b.pieces[i];
      if (!p.placed) continue;
      _blit(canvas, i, p.x.toDouble(), p.y.toDouble(), 1.0);
      final double age = b.settleAge(p, logic.now);
      if (age >= 0 && age < settleSeconds) {
        _blit(
          canvas,
          i,
          p.x.toDouble(),
          p.y.toDouble(),
          1.0,
          tint: jigsawLook.accent,
          alpha: 0.30 * (1.0 - age / settleSeconds),
        );
      }
    }

    for (final int idx in b.order) {
      final Piece p = b.pieces[idx];
      if (p.placed) continue;
      final bool held = idx == b.held;
      if (held) {
        _blit(
          canvas,
          idx,
          p.x + 6.0 * k,
          p.y + 8.0 * k,
          p.s,
          tint: Colors.black,
          alpha: 0.32,
        );
      }
      _blit(canvas, idx, p.x.toDouble(), p.y.toDouble(), p.s);
    }

    _particles(canvas, k);
    canvas.restore();
  }

  void _blit(
    Canvas canvas,
    int index,
    double x,
    double y,
    double s, {
    Color? tint,
    double alpha = 1.0,
  }) {
    if (index >= pieceArt.length) return;
    final PieceArt? a = pieceArt[index];
    if (a == null) return;
    final Paint paint = Paint()..filterQuality = FilterQuality.medium;
    if (tint != null) {
      paint.colorFilter = ColorFilter.mode(tint, BlendMode.srcATop);
    }
    if (alpha < 1.0) {
      paint.color = Colors.white.withValues(alpha: alpha);
    }
    canvas.drawImageRect(
      a.image,
      Rect.fromLTWH(0, 0, a.w.toDouble(), a.h.toDouble()),
      Rect.fromLTWH(x, y, a.w * s, a.h * s),
      paint,
    );
  }

  void _particles(Canvas canvas, double k) {
    final Effects f = logic.fx;
    final Paint add = Paint()..blendMode = BlendMode.plus;
    for (final Ring r in f.rings) {
      final double t = r.life / math.max(1e-6, r.full);
      final double rad = r.r0 * (1.0 + (1.0 - t) * ringGrow);
      final double a = t * t * 0.5;
      if (rad < 1 || a <= 0.01) continue;
      canvas.drawCircle(
        Offset(r.x, r.y),
        rad,
        Paint()
          ..blendMode = BlendMode.plus
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * k
          ..color = Color.fromARGB(
            255,
            (r.colour[0] * a).round().clamp(0, 255),
            (r.colour[1] * a).round().clamp(0, 255),
            (r.colour[2] * a).round().clamp(0, 255),
          ),
      );
    }
    final Particles p = f.parts;
    for (int i = 0; i < p.n; i++) {
      final double t = p.alphaOf(i);
      final double a = math.pow(t, 1.4).toDouble();
      add.color = Color.fromARGB(
        255,
        (p.col[i * 3] * a).round().clamp(0, 255),
        (p.col[i * 3 + 1] * a).round().clamp(0, 255),
        (p.col[i * 3 + 2] * a).round().clamp(0, 255),
      );
      final double s = math.max(1.0, p.drawSize(i)) * k;
      canvas.drawRect(Rect.fromLTWH(p.px[i], p.py[i], s, s), add);
    }
  }

  @override
  bool shouldRepaint(covariant JigsawPainter old) => true;
}
