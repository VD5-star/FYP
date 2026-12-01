import 'dart:math' as math;

import 'pieces.dart';
import 'raster.dart';

const double snapRatio = 0.34;
const double snapMin = 14.0;
const double settleSeconds = 0.22;

double snapRadius(Cut cut) =>
    math.max(snapMin, math.min(cut.cellW, cut.cellH) * snapRatio);

class Placement {
  Placement(this.piece, this.at);
  final Piece piece;
  final double at;
}

class Tray {
  const Tray(this.x, this.y, this.w, this.h);
  final int x;
  final int y;
  final int w;
  final int h;
}

class _Rand {
  _Rand(int seed) : _s = (seed & 0x7FFFFFFF) | 1;
  int _s;
  int next() {
    _s = (_s * 1103515245 + 12345) & 0x7FFFFFFF;
    return _s;
  }

  int range(int lo, int hi) {
    if (hi <= lo) return lo;
    return lo + (next() >> 8) % (hi - lo + 1);
  }

  void shuffle(List<int> a) {
    for (int i = a.length - 1; i > 0; i--) {
      final int j = (next() >> 8) % (i + 1);
      final int t = a[i];
      a[i] = a[j];
      a[j] = t;
    }
  }
}

class Board {
  Board({
    required this.cut,
    required this.pieces,
    required this.originX,
    required this.originY,
    required this.tray,
    this.trayScale = 1.0,
  });

  final Cut cut;
  final List<Piece> pieces;
  final int originX;
  final int originY;
  final Tray tray;
  final double trayScale;

  List<int> order = <int>[];
  int? held;
  int grabX = 0;
  int grabY = 0;
  final List<Placement> settled = <Placement>[];
  int moves = 0;
  double lastMove = 0.0;
  final List<double> gaps = <double>[];

  double get radius => snapRadius(cut);
  int get total => pieces.length;
  int get done => pieces.where((Piece p) => p.placed).length;
  bool get solved => done == total;

  int targetX(Piece p) => originX + p.homeX;
  int targetY(Piece p) => originY + p.homeY;

  bool inTray(num x, num y) =>
      x >= tray.x && x < tray.x + tray.w && y >= tray.y && y < tray.y + tray.h;

  void _lay(List<Piece> loose, _Rand rng) {
    if (loose.isEmpty) return;
    int mw = 1;
    int mh = 1;
    for (final Piece p in loose) {
      mw = math.max(mw, p.w);
      mh = math.max(mh, p.h);
    }
    final double pw = mw * trayScale;
    final double ph = mh * trayScale;
    final int cols = math.max(1, (tray.w / (pw * 0.92)).floor());
    final int rows = (loose.length / cols).ceil();
    final double sx = cols > 1 ? (tray.w - pw) / (cols - 1) : 0.0;
    final double sy = rows > 1 ? math.min(ph, (tray.h - ph) / (rows - 1)) : 0.0;
    final double used = sy * (rows - 1) + ph;
    final double y0 = tray.y + math.max(0.0, (tray.h - used) / 2);
    final List<int> slots = List<int>.generate(loose.length, (int i) => i);
    rng.shuffle(slots);
    for (int i = 0; i < loose.length; i++) {
      final Piece p = loose[i];
      final int slot = slots[i];
      final int c = slot % cols;
      final int r = slot ~/ cols;
      final double jx = sx * 0.12 * ((rng.range(0, 200) - 100) / 100.0);
      final double jy = sy * 0.12 * ((rng.range(0, 200) - 100) / 100.0);
      p.s = trayScale;
      final double x = tray.x + c * sx + jx + (pw - p.shownW) / 2;
      final double y = y0 + r * sy + jy + (ph - p.shownH) / 2;
      p.x = x
          .clamp(
            tray.x.toDouble(),
            math.max(tray.x.toDouble(), tray.x + tray.w - p.shownW),
          )
          .round();
      p.y = y
          .clamp(
            tray.y.toDouble(),
            math.max(tray.y.toDouble(), tray.y + tray.h - p.shownH),
          )
          .round();
    }
  }

  Board moved(int ox, int oy, Tray to, double scale, {int? seed}) {
    final Board b = Board(
      cut: cut,
      pieces: pieces,
      originX: ox,
      originY: oy,
      tray: to,
      trayScale: scale,
    );
    b.order = List<int>.of(order);
    b.settled.addAll(settled);
    b.moves = moves;
    b.lastMove = lastMove;
    b.gaps.addAll(gaps);
    for (final Piece p in pieces) {
      if (!p.placed) continue;
      p.x = b.targetX(p);
      p.y = b.targetY(p);
      p.s = 1.0;
    }
    b._lay(pieces.where((Piece p) => !p.placed).toList(), _Rand(seed ?? 1));
    return b;
  }

  void scatter({int? seed}) {
    final _Rand rng = _Rand(seed ?? 1);
    for (final Piece p in pieces) {
      p.placed = false;
    }
    _lay(pieces, rng);
    order = List<int>.generate(pieces.length, (int i) => i);
    rng.shuffle(order);
  }

  int reshuffle({int? seed}) {
    final _Rand rng = _Rand(seed ?? 1);
    held = null;
    final List<Piece> loose = pieces.where((Piece p) => !p.placed).toList();
    _lay(loose, rng);
    final List<int> idx = order.where((int i) => !pieces[i].placed).toList();
    rng.shuffle(idx);
    int k = 0;
    order = order.map((int i) => pieces[i].placed ? i : idx[k++]).toList();
    return loose.length;
  }

  bool pick(num x, num y) {
    for (int i = order.length - 1; i >= 0; i--) {
      final int idx = order[i];
      final Piece p = pieces[idx];
      if (p.placed) continue;
      if (p.hits(x, y)) {
        held = idx;
        grabX = ((x - p.x) / p.s).round();
        grabY = ((y - p.y) / p.s).round();
        p.s = 1.0;
        p.x = (x - grabX).round();
        p.y = (y - grabY).round();
        order.removeAt(i);
        order.add(idx);
        return true;
      }
    }
    return false;
  }

  void drag(num x, num y) {
    final int? h = held;
    if (h == null) return;
    final Piece p = pieces[h];
    p.x = (x - grabX).round();
    p.y = (y - grabY).round();
  }

  bool drop({double? now}) {
    final int? h = held;
    if (h == null) return false;
    final double t = now ?? _clock();
    final Piece p = pieces[h];
    held = null;
    moves++;
    if (lastMove != 0.0) gaps.add(t - lastMove);
    lastMove = t;

    final double dx = (p.x - targetX(p)).toDouble();
    final double dy = (p.y - targetY(p)).toDouble();
    if (math.sqrt(dx * dx + dy * dy) <= radius) {
      p.x = targetX(p);
      p.y = targetY(p);
      p.placed = true;
      p.s = 1.0;
      settled.add(Placement(p, t));
      order.remove(h);
      return true;
    }
    final double cx = p.x + p.w / 2;
    final double cy = p.y + p.h / 2;
    if (inTray(cx, cy) && trayScale < 1.0) {
      p.s = trayScale;
      p.x = (cx - p.shownW / 2).round();
      p.y = (cy - p.shownH / 2).round();
    }
    return false;
  }

  double settleAge(Piece piece, double now) {
    for (final Placement s in settled) {
      if (identical(s.piece, piece)) return now - s.at;
    }
    return 999.0;
  }
}

double _clock() => DateTime.now().microsecondsSinceEpoch / 1000000.0;

Board buildBoard(
  Raster image,
  int rows,
  int cols,
  int originX,
  int originY,
  Tray tray, {
  String style = styleInterlock,
  int? seed,
  double trayScale = 1.0,
}) {
  final Cut cut = makeCut(
    rows,
    cols,
    image.w,
    image.h,
    style: style,
    seed: seed,
  );
  final List<Piece> ps = cutImage(image, cut);
  final Board b = Board(
    cut: cut,
    pieces: ps,
    originX: originX,
    originY: originY,
    tray: tray,
    trayScale: trayScale,
  );
  b.scatter(seed: seed);
  return b;
}

double fitTrayScale(Tray tray, int count, int pieceW, int pieceH) {
  for (double s = 1.0; s > 0.3; s -= 0.04) {
    final int cols = (tray.w / (pieceW * s * 0.92)).floor();
    final int rows = (tray.h / (pieceH * s * 0.78)).floor();
    if (cols * rows >= count) return s;
  }
  return 0.3;
}
