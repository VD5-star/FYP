import 'dart:math' as math;

import 'art.dart';
import 'board.dart';
import 'fx.dart';
import 'photo.dart';
import 'pieces.dart';
import 'raster.dart';

const String pagePick = 'pick';
const String pageSetup = 'setup';
const String pageGame = 'game';

const List<int> sizeSteps = <int>[3, 4, 5, 6, 7, 8, 10];
const double doneFade = 1.6;
const double minPieceDp = 40.0;
const double topBarDp = 72.0;
const double marginDp = 16.0;
const double gapDp = 14.0;

const List<List<Object>> pieceWords = <List<Object>>[
  <Object>[9, 'gentle', 'a few big pieces'],
  <Object>[25, 'easy', 'room to see the picture'],
  <Object>[49, 'steady', 'a real puzzle'],
  <Object>[64, 'busy', 'small pieces, long sit'],
  <Object>[100, 'deep', 'the longest one'],
];

List<String> pieceShape(int count) {
  for (final List<Object> row in pieceWords) {
    if (count <= (row[0] as int)) {
      return <String>[row[1] as String, row[2] as String];
    }
  }
  final List<Object> last = pieceWords.last;
  return <String>[last[1] as String, last[2] as String];
}

typedef ArtSource = Raster Function(String name, int w, int h);

Raster defaultArtSource(String name, int w, int h) {
  const double ratio = artWidth / artHeight;
  int rw;
  int rh;
  if (w / h > ratio) {
    rw = w;
    rh = (w / ratio).round();
  } else {
    rw = (h * ratio).round();
    rh = h;
  }
  return renderArt(name, w: rw, h: rh);
}

class Layout {
  const Layout(this.areaX, this.areaY, this.areaW, this.areaH, this.tray);
  final int areaX;
  final int areaY;
  final int areaW;
  final int areaH;
  final Tray tray;
}

class JigsawLogic {
  JigsawLogic({
    int width = 1080,
    int height = 2000,
    this.scale = 2.6,
    this.style = styleInterlock,
    this.seed,
    ArtSource? artSource,
  }) : w = width,
       h = height,
       _art = artSource ?? defaultArtSource;

  int w;
  int h;
  double scale;
  String style;
  final int? seed;
  final ArtSource _art;

  final List<String> names = List<String>.from(artNames);
  int pick = 0;
  int sizePick = 1;
  String page = pagePick;
  String title = '';

  Board? board;
  Raster? image;
  Raster? custom;

  final Effects fx = Effects(seed: 7);
  final Map<String, Raster> artCache = <String, Raster>{};

  bool paused = false;
  bool dragging = false;
  double doneAt = 0.0;
  double now = 0.0;

  void Function()? onStart;
  void Function(double frac, double pan)? onPlaceSound;
  void Function()? onDoneSound;
  Future<Raster?> Function()? onPickOwn;
  void Function()? onChange;

  double view = 1.0;
  int _fitW = 0;
  int _fitH = 0;

  void resize(int width, int height, {double? dpr}) {
    w = width;
    h = height;
    if (dpr != null) scale = dpr;
    if (board != null && image != null && (w != _fitW || h != _fitH)) {
      refit();
    }
  }

  void refit() {
    final Board? b = board;
    final Raster? img = image;
    if (b == null || img == null) return;
    double f = 1.0;
    Layout l = layoutFor(w, h, scale);
    for (int i = 0; i < 120 && (l.areaW < img.w || l.areaH < img.h); i++) {
      f *= 1.03;
      l = layoutFor((w * f).round(), (h * f).round(), scale * f);
    }
    final int cell = math.max(img.w ~/ b.cut.cols, img.h ~/ b.cut.rows);
    final int padded = (cell * 1.5).round();
    board = b.moved(
      l.areaX + (l.areaW - img.w) ~/ 2,
      l.areaY + (l.areaH - img.h) ~/ 2,
      l.tray,
      fitTrayScale(l.tray, b.total, padded, padded),
      seed: seed,
    );
    view = 1.0 / f;
    _fitW = w;
    _fitH = h;
  }

  Layout layout() => layoutFor(w, h, scale);

  Layout layoutFor(int w, int h, double scale) {
    final int m = (marginDp * scale).round();
    final int top = (topBarDp * scale).round();
    final int gap = (gapDp * scale).round();
    if (h >= w) {
      final int aw = w - 2 * m;
      final int ah = math.min(((h - top) * 0.52).round(), (aw * 1.25).round());
      final int ty = top + ah + gap;
      return Layout(m, top, aw, ah, Tray(0, ty, w, math.max(1, h - ty - m)));
    }
    final int ah = h - top - m;
    final int aw = math.min((w * 0.58).round() - 2 * m, (ah * 1.4).round());
    final int tx = m + aw + gap;
    return Layout(m, top, aw, ah, Tray(tx, top, math.max(1, w - tx), ah));
  }

  List<int> sizeOptions() {
    final Layout l = layout();
    final double minPx = minPieceDp * scale;
    final List<int> out = <int>[];
    for (final int s in sizeSteps) {
      if (math.min(l.areaW / s, l.areaH / s) >= minPx) out.add(s);
    }
    return out.isEmpty ? <int>[sizeSteps.first] : out;
  }

  int get side {
    final List<int> opts = sizeOptions();
    final int want = sizeSteps[sizePick.clamp(0, sizeSteps.length - 1)];
    if (opts.contains(want)) return want;
    return want > opts.last ? opts.last : opts.first;
  }

  set side(int s) {
    final int i = sizeSteps.indexOf(s);
    if (i != -1) sizePick = i;
  }

  void choosePicture(int i) {
    pick = i.clamp(0, names.length - 1);
    custom = null;
    toSetup();
  }

  Future<void> chooseOwn() async {
    final Future<Raster?> Function()? f = onPickOwn;
    if (f == null) return;
    final Raster? r = await f();
    if (r == null) return;
    custom = r;
    toSetup();
    onChange?.call();
  }

  Raster artAt(String name, int aw, int ah) {
    final String key = '$name:$aw:$ah';
    final Raster? hit = artCache[key];
    if (hit != null) return hit;
    final Raster made = _art(name, aw, ah);
    artCache.clear();
    artCache[key] = made;
    return made;
  }

  void cacheArt(String name, int aw, int ah, Raster r) {
    artCache['$name:$aw:$ah'] = r;
  }

  bool artReady(String name, int aw, int ah) =>
      artCache.containsKey('$name:$aw:$ah');

  Raster sourceImage() {
    final Layout l = layout();
    if (custom != null) {
      title = 'yours';
      return custom!;
    }
    title = names[pick];
    return artAt(title, l.areaW, l.areaH);
  }

  Raster fitForCut(Raster src) {
    final Layout l = layout();
    return snapToGrid(coverRaster(src, l.areaW, l.areaH), side, side);
  }

  double trayScaleFor(Raster img, int n) {
    final Layout l = layout();
    final int cell = math.max(img.w ~/ n, img.h ~/ n);
    final int padded = (cell * 1.5).round();
    return fitTrayScale(l.tray, n * n, padded, padded);
  }

  int originX(Raster img) {
    final Layout l = layout();
    return l.areaX + (l.areaW - img.w) ~/ 2;
  }

  int originY(Raster img) {
    final Layout l = layout();
    return l.areaY + (l.areaH - img.h) ~/ 2;
  }

  void startWith(Raster img, Board made) {
    image = img;
    board = made;
    view = 1.0;
    _fitW = w;
    _fitH = h;
    doneAt = 0.0;
    paused = false;
    fx.clear();
    page = pageGame;
  }

  void start() {
    final Raster img = fitForCut(sourceImage());
    final int n = side;
    startWith(
      img,
      buildBoard(
        img,
        n,
        n,
        originX(img),
        originY(img),
        layout().tray,
        style: style,
        seed: seed,
        trayScale: trayScaleFor(img, n),
      ),
    );
  }

  void again() {
    final void Function()? f = onStart;
    if (f != null) {
      f();
      return;
    }
    start();
  }

  void toMenu() {
    board = null;
    image = null;
    custom = null;
    doneAt = 0.0;
    paused = false;
    page = pagePick;
    fx.clear();
  }

  void toSetup() {
    board = null;
    image = null;
    doneAt = 0.0;
    paused = false;
    page = pageSetup;
    fx.clear();
  }

  void openPause() {
    final Board? b = board;
    if (paused || b == null || b.solved) return;
    paused = true;
    dragging = false;
    b.held = null;
  }

  void closePause() {
    paused = false;
  }

  void shuffle() {
    board?.reshuffle(seed: seed);
    paused = false;
  }

  bool solvedView() => board != null && board!.solved && doneAt > 0.0;

  void pointerDown(double x, double y) {
    dragging = false;
    final Board? b = board;
    if (paused || b == null || b.solved) return;
    dragging = b.pick(x, y);
    if (dragging) fx.lift(x, y);
  }

  void pointerMove(double x, double y) {
    if (dragging) board?.drag(x, y);
  }

  void pointerUp(double x, double y) {
    if (!dragging) return;
    dragging = false;
    final Board? b = board;
    if (b == null) return;
    final int? h0 = b.held;
    final Piece? held = h0 == null ? null : b.pieces[h0];
    if (b.drop(now: now)) {
      final double frac = b.done / math.max(1, b.total);
      double pan = 0.0;
      if (held != null) {
        final double cx = held.x + held.w * 0.5;
        final double cy = held.y + held.h * 0.5;
        final double rad = math.min(b.cut.cellW, b.cut.cellH) * 0.5;
        fx.place(cx, cy, rad, strength: 0.8 + frac * 0.5);
        pan = ((cx / math.max(1, w)) * 2.0 - 1.0).clamp(-1.0, 1.0);
      }
      onPlaceSound?.call(frac, pan * 0.6);
    } else if (held != null) {
      held.x = held.x.clamp(0, math.max(0, w - held.shownW.round()));
      held.y = held.y.clamp(0, math.max(0, h - held.shownH.round()));
    }
  }

  void step(double t, double dt) {
    now = t;
    fx.step(dt.clamp(0.0, 0.05));
    final Board? b = board;
    if (b == null || !b.solved || page != pageGame) return;
    if (doneAt == 0.0) {
      doneAt = t;
      fx.finish(w, h);
      onDoneSound?.call();
    }
  }

  double doneAlpha(double now) =>
      doneAt == 0.0 ? 0.0 : math.min(1.0, (now - doneAt) / doneFade);
}
