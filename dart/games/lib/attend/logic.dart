import 'dart:math' as math;

import '../core/synth.dart';
import 'session.dart';

const String pageMenu = 'menu';
const String pageRun = 'run';
const String pageOver = 'over';

const double overFade = 1.4;
const double dialSpan = math.pi / 2;

double dialAngle(int minutes) {
  final int m = clampMinutes(minutes);
  if (m <= defaultMinutes) {
    return -dialSpan * (defaultMinutes - m) / (defaultMinutes - minMinutes);
  }
  return dialSpan * (m - defaultMinutes) / (maxMinutes - defaultMinutes);
}

int dialMinutes(double angle) {
  final double a = angle.clamp(-dialSpan, dialSpan);
  if (a <= 0) {
    return clampMinutes(
      (defaultMinutes + a / dialSpan * (defaultMinutes - minMinutes)).round(),
    );
  }
  return clampMinutes(
    (defaultMinutes + a / dialSpan * (maxMinutes - defaultMinutes)).round(),
  );
}

class AttendLogic {
  AttendLogic({
    int minutes = defaultMinutes,
    this.seed,
    int volume = volDefault,
  }) : minutes = clampMinutes(minutes),
       _volume = volume.clamp(volMin, volMax);

  int minutes;
  final int? seed;
  final int _volume;

  String page = pageMenu;
  Session? sess;
  bool ready = false;
  bool quitting = false;
  double overAt = 0.0;

  int get volume => _volume;
  bool get muted => _volume <= volMin;
  bool get paused => page == pageRun && sess != null && sess!.paused;
  bool get soundShouldPlay =>
      page == pageRun && !paused && !muted && sess != null;

  void setMinutesFromAngle(double angle) {
    minutes = dialMinutes(angle);
  }

  void begin() {
    if (!ready) return;
    sess = Session(minutes: minutes, seed: seed);
    page = pageRun;
    overAt = 0.0;
  }

  void toMenu() {
    sess = null;
    page = pageMenu;
    overAt = 0.0;
  }

  void openPause() {
    if (page != pageRun || sess == null || sess!.finished) return;
    if (!sess!.paused) sess!.togglePause();
  }

  void closePause() {
    if (sess != null && sess!.paused) sess!.togglePause();
  }

  void quit() {
    quitting = true;
  }

  void step(double dt, double now) {
    if (page != pageRun || sess == null) return;
    sess!.advance(dt);
    if (sess!.finished && page != pageOver) {
      page = pageOver;
      overAt = now;
    }
  }

  ShapeBand get shape => shapeFor(minutes);
}
