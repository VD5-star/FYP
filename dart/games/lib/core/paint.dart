import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

class Skin {
  const Skin({
    required this.bg,
    required this.text,
    required this.dim,
    required this.faint,
    required this.card,
    required this.cardOn,
    required this.edge,
    required this.accent,
    required this.panel,
  });

  final Color bg;
  final Color text;
  final Color dim;
  final Color faint;
  final Color card;
  final Color cardOn;
  final Color edge;
  final Color accent;
  final Color panel;
}

TextPainter layoutText(String s, double size, Color c, {bool bold = false}) {
  final TextPainter tp = TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(
        color: c,
        fontSize: size,
        height: 1.0,
        fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
        letterSpacing: 0.2,
      ),
    ),
    textDirection: TextDirection.ltr,
  );
  tp.layout();
  return tp;
}

void textAt(
  Canvas canvas,
  String s,
  double x,
  double y,
  double size,
  Color c, {
  bool bold = false,
}) {
  layoutText(s, size, c, bold: bold).paint(canvas, Offset(x, y));
}

void textCentre(
  Canvas canvas,
  String s,
  double cx,
  double cy,
  double size,
  Color c, {
  bool bold = false,
}) {
  final TextPainter tp = layoutText(s, size, c, bold: bold);
  tp.paint(canvas, Offset(cx - tp.width / 2, cy - tp.height / 2));
}

void dimScreen(Canvas canvas, Size size, double alpha) {
  canvas.drawRect(
    Offset.zero & size,
    Paint()..color = Colors.black.withValues(alpha: alpha),
  );
}

Future<ui.Image> imageFromPixels(Uint8List rgba, int w, int h) {
  final Completer<ui.Image> done = Completer<ui.Image>();
  ui.decodeImageFromPixels(rgba, w, h, ui.PixelFormat.rgba8888, done.complete);
  return done.future;
}
