import 'dart:math' as math;

import 'points.dart';

class ViewMap {
  ViewMap(
    this.frameW,
    this.frameH,
    this.viewW,
    this.viewH, {
    this.top = 0.0,
    this.bottom = 0.0,
    this.right = 0.0,
  }) {
    final double roomW = math.max(1.0, viewW - right);
    final double roomH = math.max(1.0, viewH - top - bottom);
    s = math.min(roomW / frameW, roomH / frameH);
    playW = frameW * s;
    playH = frameH * s;
    left = ((viewW - playW) / 2).clamp(0.0, math.max(0.0, roomW - playW));
    upper = ((viewH - playH) / 2).clamp(
      top,
      math.max(top, viewH - bottom - playH),
    );
  }

  final double frameW;
  final double frameH;
  final double viewW;
  final double viewH;
  final double top;
  final double bottom;
  final double right;
  late final double s;
  late final double playW;
  late final double playH;
  late final double left;
  late final double upper;

  double x(double fx) => fx * s;
  double y(double fy) => fy * s;

  Points apply(Points p) {
    final Points out = Points(p.count);
    for (int i = 0; i < p.count; i++) {
      out.xs[i] = x(p.xs[i]);
      out.ys[i] = y(p.ys[i]);
    }
    return out;
  }

  static bool usable(double fw, double fh, double vw, double vh) =>
      fw > 1e-9 && fh > 1e-9 && vw > 1e-9 && vh > 1e-9;
}

int turnFor(int sensor, int device, {required bool front}) {
  if (front) return (sensor + device) % 360;
  return (sensor - device + 360) % 360;
}

List<double> uprightSize(double w, double h, int sensorDegrees) {
  final int d = sensorDegrees % 360;
  if (d == 90 || d == 270) return <double>[h, w];
  return <double>[w, h];
}
