import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/ui.dart';
import 'logic.dart';
import 'session.dart';

class MinuteDial extends StatelessWidget {
  const MinuteDial({
    super.key,
    required this.look,
    required this.minutes,
    required this.onChanged,
  });

  final Look look;
  final int minutes;
  final ValueChanged<double> onChanged;

  void _at(Offset p, Size size) {
    final Offset pivot = Offset(size.width / 2, size.height);
    final Offset d = p - pivot;
    if (d.distance < 8) return;
    onChanged(math.atan2(d.dx, -d.dy));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final double w = math.min(c.maxWidth, 340);
        final Size size = Size(w, w / 2 + 12);
        return Center(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanDown: (DragDownDetails d) => _at(d.localPosition, size),
            onPanUpdate: (DragUpdateDetails d) => _at(d.localPosition, size),
            child: CustomPaint(
              size: size,
              painter: _DialPainter(look: look, minutes: minutes),
            ),
          ),
        );
      },
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter({required this.look, required this.minutes});

  final Look look;
  final int minutes;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset pivot = Offset(size.width / 2, size.height - 6);
    final double r = size.width / 2 - 18;
    final Rect box = Rect.fromCircle(center: pivot, radius: r);

    canvas.drawArc(
      box,
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = look.surfaceHi
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round,
    );

    final double a = dialAngle(minutes);
    canvas.drawArc(
      box,
      -math.pi / 2,
      a,
      false,
      Paint()
        ..color = look.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round,
    );

    for (int m = minMinutes; m <= maxMinutes; m++) {
      final double t = dialAngle(m);
      final Offset dir = Offset(math.sin(t), -math.cos(t));
      final bool big =
          m == defaultMinutes || m == minMinutes || m == maxMinutes;
      canvas.drawLine(
        pivot + dir * (r - 22),
        pivot + dir * (r - (big ? 34 : 28)),
        Paint()
          ..color = m == minutes ? look.text : look.faint
          ..strokeWidth = big ? 3 : 2
          ..strokeCap = StrokeCap.round,
      );
    }

    final Offset dir = Offset(math.sin(a), -math.cos(a));
    canvas.drawLine(
      pivot,
      pivot + dir * (r - 4),
      Paint()
        ..color = look.text
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(pivot + dir * r, 13, Paint()..color = look.text);
    canvas.drawCircle(pivot, 9, Paint()..color = look.text);
  }

  @override
  bool shouldRepaint(covariant _DialPainter old) => old.minutes != minutes;
}
