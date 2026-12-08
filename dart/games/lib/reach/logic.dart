import '../core/synth.dart';
import 'angles.dart';
import 'body.dart';
import 'cameras.dart';
import 'engine.dart';
import 'points.dart';
import 'pose_source.dart';
import 'targets.dart';
import 'view.dart';

const int minMinutes = 1;
const int maxMinutes = 10;
const int defaultMinutes = 1;

const double summaryFade = 0.9;
const double hudHeight = 96.0;
const double footHeight = 24.0;
const double sideWidth = 128.0;
const double wideEdge = 12.0;

const List<List<Object>> shapes = <List<Object>>[
  <Object>[2, 'quick', 'a short warm up'],
  <Object>[4, 'steady', 'long enough to find a rhythm'],
  <Object>[7, 'full', 'a proper session'],
  <Object>[10, 'long', 'settle in and keep moving'],
];

int clampMinutes(int m) => m.clamp(minMinutes, maxMinutes);

List<String> shape(int minutes) {
  final int m = clampMinutes(minutes);
  for (final List<Object> row in shapes) {
    if (m <= (row[0] as int)) {
      return <String>[row[1] as String, row[2] as String];
    }
  }
  final List<Object> last = shapes.last;
  return <String>[last[1] as String, last[2] as String];
}

const String pageMenu = 'menu';
const String pagePlay = 'play';

String clockText(double seconds) {
  final int s = seconds.toInt();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

List<List<String>> summaryStats(Summary summary, String mode) {
  final List<List<String>> stats = <List<String>>[
    <String>['touched', '${summary.hits}'],
    <String>['time', clockText(summary.seconds)],
  ];
  if (mode == timed) {
    stats.insert(0, <String>['score', '${summary.score}']);
    stats.add(<String>['bonus', '${summary.bonus}']);
  }
  return stats;
}

String bandBreakdown(Summary summary) {
  if (summary.bands.isEmpty) return '';
  final List<String> keys = summary.bands.keys.toList()..sort();
  return keys.map((String k) => '$k ${summary.bands[k]}').join('   ');
}

class ReachLogic {
  ReachLogic({
    double width = 412,
    double height = 860,
    int minutes = defaultMinutes,
    String mode = timed,
    int? seed,
    this.trackingNote = '',
  }) : w = width,
       h = height,
       _minutes = clampMinutes(minutes),
       _mode = mode,
       engine = ReachEngine(
         mode: mode,
         duration: clampMinutes(minutes) * 60.0,
         seed: seed,
       );

  double w;
  double h;
  int _minutes;
  String _mode;
  String trackingNote;

  final ReachEngine engine;
  final BodyTracker tracker = BodyTracker();

  String page = pageMenu;
  int volume = volDefault;
  double now = 0.0;
  double? finishedAt;
  bool closed = false;
  bool tracking = false;

  ViewMap? view;
  List<double>? burst;
  double burstAt = -1.0;
  String burstBand = near;
  Points? screenPoints;
  double? screenTorso;

  List<CameraChoice> cameras = const <CameraChoice>[];
  int cameraIndex = -1;
  Future<bool> Function(int index)? onPickCamera;

  void Function(Hit hit)? onHitSound;
  void Function()? onDoneSound;
  void Function()? onClose;

  bool get wide => w > h;
  double get top => wide ? wideEdge : hudHeight;
  double get bottom => wide ? wideEdge : footHeight;
  double get right => wide ? sideWidth : 0.0;

  ViewMap mapFor(double frameW, double frameH) =>
      ViewMap(frameW, frameH, w, h, top: top, bottom: bottom, right: right);

  int get minutes => _minutes;
  String get mode => _mode;
  bool get inMenu => page == pageMenu;
  bool get showSummary => page == pagePlay && engine.state.phase == finished;
  bool get showPause => page == pagePlay && engine.state.phase == paused;
  bool get hasCameraChoice => cameras.length > 1;
  double get playW => view?.playW ?? w;
  double get playH => view?.playH ?? h - top;

  String get cameraLabel {
    if (cameraIndex < 0 || cameraIndex >= cameras.length) return 'camera';
    return labelFor(cameras, cameras[cameraIndex]);
  }

  List<String> get shapeWords => shape(_minutes);

  void resize(double width, double height) {
    w = width;
    h = height;
  }

  void setCameras(List<CameraChoice> found, int index) {
    cameras = found;
    cameraIndex = index;
  }

  Future<void> cycleCamera() async {
    if (!hasCameraChoice) return;
    final int wanted = nextIndex(cameras, cameraIndex);
    final Future<bool> Function(int index)? pick = onPickCamera;
    if (pick == null) {
      cameraIndex = wanted;
      return;
    }
    if (await pick(wanted)) {
      cameraIndex = wanted;
      tracker.reset();
      screenPoints = null;
      screenTorso = null;
    }
  }

  void setMode(String mode) {
    _mode = mode;
    engine.mode = mode;
  }

  void setMinutes(int m) {
    _minutes = clampMinutes(m);
  }

  void begin() {
    engine.mode = _mode;
    engine.duration = _minutes * 60.0;
    engine.reset();
    burst = null;
    finishedAt = null;
    closed = false;
    page = pagePlay;
  }

  void toMenu() {
    page = pageMenu;
    finishedAt = null;
  }

  void pause() {
    engine.pause(now);
  }

  void resume() {
    engine.resume(now);
  }

  void finish() {
    engine.beginEnding(now);
    engine.finish(now);
    if (finishedAt == null) {
      finishedAt = now;
      onDoneSound?.call();
    }
  }

  void close() {
    closed = true;
    onClose?.call();
  }

  void step(PoseFrame? frame, double t) {
    now = t;
    if (frame != null && ViewMap.usable(frame.width, frame.height, w, h)) {
      tracker.update(frame);
      final ViewMap m = mapFor(frame.width, frame.height);
      view = m;
      final Points? p = tracker.points;
      final double? torso = tracker.torso;
      screenPoints = p == null ? null : m.apply(p);
      screenTorso = torso == null ? null : torso * m.s;
    } else {
      screenPoints = null;
      screenTorso = null;
    }
    tracking = screenTorso != null;

    if (page != pagePlay) return;

    if (tracking) {
      final Target? before = engine.target;
      final List<Hit> scored = engine.update(
        screenPoints,
        tracker.visibility,
        idx,
        screenTorso,
        t,
        playW,
        playH,
      );
      for (final Hit hit in scored) {
        onHitSound?.call(hit);
      }
      if (scored.isNotEmpty && before != null) {
        burst = <double>[before.x, before.y, before.radius];
        burstAt = t;
        burstBand = scored.last.band;
      }
    } else {
      engine.update(null, null, idx, null, t, playW, playH);
    }

    if (engine.state.phase == finished && finishedAt == null) {
      finishedAt = t;
      onDoneSound?.call();
    }
  }

  double summaryAlpha(double t) {
    final double? at = finishedAt;
    if (at == null) return 0.0;
    return ((t - at) / summaryFade).clamp(0.0, 1.0);
  }

  Summary summary() => engine.summary(now);

  double unit() {
    final double? t = screenTorso;
    return t == null ? 4.0 : t / 22.0;
  }

  List<Target> get liveTargets => engine.targets;

  Points? get drawPoints => screenPoints;

  List<double>? get drawVisibility => tracker.visibility;

  List<bool>? get drawDiscarded => tracker.discarded;
}
