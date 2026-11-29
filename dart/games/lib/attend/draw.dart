import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/paint.dart';
import '../core/ui.dart';
import 'logic.dart';
import 'session.dart';
import 'sounds.dart';

const Skin attendSkin = Skin(
  bg: Color(0xFF0B0F14),
  text: Color(0xFFF1F4F7),
  dim: Color(0xFFC3CCD6),
  faint: Color(0xFF8A96A3),
  card: Color(0x26FFFFFF),
  cardOn: Color(0x40FFFFFF),
  edge: Color(0x40FFFFFF),
  accent: Color(0xFFE8F1F4),
  panel: Color(0xF01A2129),
);

const Look attendLook = Look(
  top: Color(0xFF15506A),
  bottom: Color(0xFF071822),
  accent: Color(0xFFBFE9F0),
  onAccent: Color(0xFF0B2A33),
  text: Color(0xFFF1F4F7),
  dim: Color(0xFFC3CCD6),
  faint: Color(0xFF9AA8B4),
  sheet: Color(0xFF10232C),
);

const int glowOrbs = 3;
const double glowSpeed = 0.06;

class Palette {
  const Palette(this.top, this.bottom, this.glow);

  final Color top;
  final Color bottom;
  final Color glow;
}

const Map<String, Palette> palettes = <String, Palette>{
  'stream': Palette(Color(0xFF15506A), Color(0xFF071822), Color(0xFF5FC3D6)),
  'bowl': Palette(Color(0xFF6A4318), Color(0xFF1C1007), Color(0xFFF2B866)),
  'breeze': Palette(Color(0xFF2C5A3F), Color(0xFF0A1A12), Color(0xFF9AD8A9)),
  'strings': Palette(Color(0xFF3E3172), Color(0xFF110D26), Color(0xFFB6A3F0)),
  'deep': Palette(Color(0xFF5E2150), Color(0xFF1A0716), Color(0xFFE07FC0)),
};

Palette mixPalette(Map<String, double> weights) {
  double total = 0;
  for (final double v in weights.values) {
    total += v;
  }
  if (total <= 0) return palettes[soundNames.first]!;
  final List<double> acc = List<double>.filled(9, 0.0);
  weights.forEach((String k, double v) {
    final Palette? p = palettes[k];
    if (p == null || v <= 0) return;
    final double w = v / total;
    int i = 0;
    for (final Color c in <Color>[p.top, p.bottom, p.glow]) {
      acc[i++] += c.r * w;
      acc[i++] += c.g * w;
      acc[i++] += c.b * w;
    }
  });
  Color at(int i) =>
      Color.from(alpha: 1, red: acc[i], green: acc[i + 1], blue: acc[i + 2]);
  return Palette(at(0), at(3), at(6));
}

const Map<String, String> stagePrompts = <String, String>{
  stageFocus: 'stay with',
  stageSwitch: 'now move to',
  stageDivide: 'hold them all at once',
  stageSettle: 'let it all go',
};

class AttendPainter extends CustomPainter {
  AttendPainter({required this.logic, required this.now, required this.repaint})
    : super(repaint: repaint);

  final AttendLogic logic;
  final double now;
  final Listenable repaint;

  @override
  void paint(Canvas canvas, Size size) {
    final Session? s = logic.sess;
    if (logic.page == pageMenu || s == null) {
      _backdrop(canvas, size, palettes[soundNames.first]!, now);
      return;
    }
    _session(canvas, size, s);
    if (logic.page == pageOver) {
      final double a = math.min(1.0, (now - logic.overAt) / overFade);
      dimScreen(canvas, size, 0.45 * a);
    }
  }

  void _backdrop(Canvas canvas, Size size, Palette p, double t) {
    final Rect all = Offset.zero & size;
    canvas.drawRect(
      all,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, size.height),
          <Color>[p.top, p.bottom],
        ),
    );
    final double big = math.max(size.width, size.height);
    for (int i = 0; i < glowOrbs; i++) {
      final double ph = t * glowSpeed + i * (2 * math.pi / glowOrbs);
      final Offset c = Offset(
        size.width * (0.5 + 0.32 * math.sin(ph + i)),
        size.height * (0.45 + 0.28 * math.cos(ph * 0.7 + i * 1.3)),
      );
      final double r = big * (0.38 + 0.06 * math.sin(ph * 1.3 + i));
      canvas.drawRect(
        all,
        Paint()
          ..shader = ui.Gradient.radial(c, r, <Color>[
            p.glow.withValues(alpha: 0.20),
            p.glow.withValues(alpha: 0.0),
          ]),
      );
    }
  }

  void _session(Canvas canvas, Size size, Session s) {
    final Palette pal = mixPalette(s.sceneWeights());
    _backdrop(canvas, size, pal, s.position);
    _breath(canvas, size, s, pal);

    final String stage = s.stage;
    final String? t = s.target;
    final double cy = size.height / 2;
    if (stage == stageFocus || stage == stageSwitch) {
      textCentre(
        canvas,
        stagePrompts[stage] ?? '',
        size.width / 2,
        cy - 34,
        19,
        attendSkin.dim,
      );
      textCentre(
        canvas,
        soundLabels[t] ?? t ?? '',
        size.width / 2,
        cy + 26,
        38,
        attendSkin.text,
      );
    } else if (stage == stageDivide) {
      textCentre(
        canvas,
        stagePrompts[stage] ?? '',
        size.width / 2,
        cy + 8,
        28,
        attendSkin.text,
      );
    } else if (stage == stageSettle) {
      textCentre(
        canvas,
        stagePrompts[stage] ?? '',
        size.width / 2,
        cy + 8,
        28,
        attendSkin.dim,
      );
    }

    _bar(canvas, size, s);
  }

  void _breath(Canvas canvas, Size size, Session s, Palette p) {
    final double ph = (s.position / 9.0) % 1.0;
    final double k = 0.5 - 0.5 * math.cos(2 * math.pi * ph);
    final double r = math.min(size.width, size.height - 90) * (0.30 + 0.05 * k);
    final Offset c = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          c,
          r,
          <Color>[
            p.glow.withValues(alpha: 0.0),
            p.glow.withValues(alpha: 0.10 + 0.10 * k),
          ],
          <double>[0.6, 1.0],
        ),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = p.glow.withValues(alpha: 0.35 + 0.30 * k)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  void _bar(Canvas canvas, Size size, Session s) {
    final double w = math.min(size.width * 0.52, 420.0);
    final double x0 = (size.width - w) / 2;
    final double y = size.height - 42;
    canvas.drawLine(
      Offset(x0, y),
      Offset(x0 + w, y),
      Paint()
        ..color = attendSkin.card
        ..strokeWidth = 3,
    );
    canvas.drawLine(
      Offset(x0, y),
      Offset(x0 + w * s.progress, y),
      Paint()
        ..color = attendSkin.accent
        ..strokeWidth = 3,
    );
    textCentre(
      canvas,
      clockText(s.remaining),
      size.width / 2,
      y - 22,
      14,
      attendSkin.faint,
    );
  }

  @override
  bool shouldRepaint(covariant AttendPainter old) => true;
}
