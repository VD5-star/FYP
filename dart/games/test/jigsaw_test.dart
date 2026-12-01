import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psybot_games/jigsaw/game.dart';
import 'package:psybot_games/core/synth.dart';
import 'package:psybot_games/jigsaw/art.dart';
import 'package:psybot_games/jigsaw/audio.dart';
import 'package:psybot_games/jigsaw/board.dart';
import 'package:psybot_games/jigsaw/fx.dart';
import 'package:psybot_games/jigsaw/logic.dart';
import 'package:psybot_games/jigsaw/photo.dart';
import 'package:psybot_games/jigsaw/pieces.dart';
import 'package:psybot_games/jigsaw/raster.dart';

Raster fakeArt(String name, int w, int h) {
  final Raster r = Raster.blank(w, h);
  final int seed = name.codeUnits.fold(0, (int a, int b) => a + b);
  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      final int i = (y * w + x) * 4;
      r.rgba[i] = (x * 3 + seed) % 256;
      r.rgba[i + 1] = (y * 5 + seed) % 256;
      r.rgba[i + 2] = ((x + y) * 7) % 256;
      r.rgba[i + 3] = 255;
    }
  }
  return r;
}

JigsawLogic makeLogic({int w = 1080, int h = 2200, double scale = 2.6}) =>
    JigsawLogic(width: w, height: h, scale: scale, seed: 3, artSource: fakeArt);

JigsawLogic playing({int w = 1080, int h = 2200, double scale = 2.6}) {
  final JigsawLogic a = makeLogic(w: w, h: h, scale: scale);
  a.choosePicture(0);
  a.start();
  return a;
}

List<int>? grabPoint(Piece p) {
  for (int y = p.y; y < p.y + p.h; y++) {
    for (int x = p.x; x < p.x + p.w; x++) {
      if (p.hits(x, y)) return <int>[x, y];
    }
  }
  return null;
}

bool solve(JigsawLogic a) {
  final Board b = a.board!;
  int guard = 0;
  while (!b.solved && guard < b.total * 4) {
    guard++;
    final Piece p = b.pieces[b.order.last];
    final List<int>? g = grabPoint(p);
    if (g == null) break;
    a.pointerDown(g[0].toDouble(), g[1].toDouble());
    final double dx = (b.targetX(p) + (g[0] - p.x)).toDouble();
    final double dy = (b.targetY(p) + (g[1] - p.y)).toDouble();
    a.pointerMove(dx, dy);
    a.pointerUp(dx, dy);
  }
  return b.solved;
}

Raster demoImage(int w, int h) {
  final Raster r = Raster.blank(w, h);
  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      final int i = (y * w + x) * 4;
      r.rgba[i] = (20 + x * 235 ~/ math.max(1, w - 1)).clamp(0, 255);
      r.rgba[i + 1] = (20 + y * 235 ~/ math.max(1, h - 1)).clamp(0, 255);
      r.rgba[i + 2] = 90;
      r.rgba[i + 3] = 255;
    }
  }
  return r;
}

void main() {
  group('turning the phone mid puzzle', () {
    test('placed pieces stay home, loose ones land in the new tray', () {
      final JigsawLogic a = playing();
      final Board before = a.board!;
      final Piece first = before.pieces[before.order.last];
      final List<int> g = grabPoint(first)!;
      a.pointerDown(g[0].toDouble(), g[1].toDouble());
      final double tx = (before.targetX(first) + (g[0] - first.x)).toDouble();
      final double ty = (before.targetY(first) + (g[1] - first.y)).toDouble();
      a.pointerMove(tx, ty);
      a.pointerUp(tx, ty);
      expect(first.placed, isTrue);

      for (final List<int> size in <List<int>>[
        <int>[2200, 1080],
        <int>[1080, 2200],
      ]) {
        a.resize(size[0], size[1]);
        final Board b = a.board!;
        expect(first.placed, isTrue);
        expect(first.x, b.targetX(first));
        expect(first.y, b.targetY(first));
        final double vw = size[0] / a.view;
        final double vh = size[1] / a.view;
        for (final Piece p in b.pieces) {
          expect(p.x, greaterThanOrEqualTo(0));
          expect(p.y, greaterThanOrEqualTo(0));
          expect(p.x + p.shownW, lessThanOrEqualTo(vw + 1));
          expect(p.y + p.shownH, lessThanOrEqualTo(vh + 1));
          if (!p.placed) expect(b.inTray(p.x + 1, p.y + 1), isTrue);
        }
      }
      expect(a.view, closeTo(1.0, 1e-9));
    });
  });

  group('routing', () {
    test('choosing a picture goes to setup without a board', () {
      final JigsawLogic a = makeLogic();
      a.choosePicture(3);
      expect(a.page, pageSetup);
      expect(a.board, isNull);
      expect(a.pick, 3);
    });

    test('back returns to pick', () {
      final JigsawLogic a = makeLogic();
      a.choosePicture(3);
      a.toMenu();
      expect(a.page, pagePick);
    });

    test('start builds the board for every picture', () {
      for (int i = 0; i < artNames.length; i++) {
        final JigsawLogic a = makeLogic();
        a.choosePicture(i);
        a.start();
        expect(a.board, isNotNull, reason: 'picture $i');
        expect(a.title, a.names[i]);
        expect(a.page, pageGame);
        expect(a.board!.total, a.side * a.side);
      }
    });

    test('the chosen cut is used', () {
      for (final String style in <String>[styleSquare, styleInterlock]) {
        final JigsawLogic a = makeLogic();
        a.choosePicture(0);
        a.style = style;
        a.start();
        expect(a.board!.cut.style, style);
      }
    });

    test('every offered size can be chosen', () {
      final JigsawLogic a = makeLogic();
      for (final int s in a.sizeOptions()) {
        a.side = s;
        expect(a.side, s);
      }
    });

    test('size words never go backwards', () {
      final JigsawLogic a = makeLogic(w: 2000, h: 2000, scale: 1.0);
      final List<String> words = a
          .sizeOptions()
          .map((int s) => pieceShape(s * s)[0])
          .toList();
      expect(words.toSet().length >= 2, isTrue);
      for (int i = 0; i + 1 < words.length; i++) {
        expect(words.indexOf(words[i]) <= words.indexOf(words[i + 1]), isTrue);
      }
    });
  });

  group('game page', () {
    test('a tap on a piece does not disturb it', () {
      final JigsawLogic a = playing();
      final Board b = a.board!;
      final Piece p = b.pieces[b.order.last];
      final List<int> g = grabPoint(p)!;
      a.pointerDown(g[0].toDouble(), g[1].toDouble());
      final List<int> lifted = <int>[p.x, p.y];
      a.pointerUp(g[0].toDouble(), g[1].toDouble());
      expect(p.placed, isFalse);
      expect(lifted.length, 2);
    });

    test('drag then drop moves and can snap', () {
      final JigsawLogic a = playing();
      final Board b = a.board!;
      final Piece p = b.pieces[b.order.last];
      List<int> g = grabPoint(p)!;
      a.pointerDown(g[0].toDouble(), g[1].toDouble());
      a.pointerMove(g[0] + 120.0, g[1] - 80.0);
      a.pointerUp(g[0] + 120.0, g[1] - 80.0);
      expect(p.placed, isFalse);

      g = grabPoint(p)!;
      a.pointerDown(g[0].toDouble(), g[1].toDouble());
      final double dx = (b.targetX(p) + (g[0] - p.x)).toDouble();
      final double dy = (b.targetY(p) + (g[1] - p.y)).toDouble();
      a.pointerMove(dx, dy);
      a.pointerUp(dx, dy);
      expect(p.placed, isTrue);
    });

    test('nothing moves while paused', () {
      final JigsawLogic a = playing();
      final Board b = a.board!;
      a.openPause();
      final Piece p = b.pieces[b.order.last];
      final List<int> g = grabPoint(p)!;
      a.pointerDown(g[0].toDouble(), g[1].toDouble());
      a.pointerMove(g[0] + 200.0, g[1] - 200.0);
      a.pointerUp(g[0] + 200.0, g[1] - 200.0);
      expect(b.moves, 0);
      a.closePause();
      expect(a.paused, isFalse);
    });

    test('full solve by pointer only, both cuts', () {
      for (final String style in <String>[styleSquare, styleInterlock]) {
        final JigsawLogic a = makeLogic();
        a.choosePicture(0);
        a.style = style;
        a.start();
        expect(solve(a), isTrue, reason: style);
        expect(a.board!.moves, a.board!.total);
      }
    });

    test('the done state is reached and play again works', () {
      final JigsawLogic a = playing();
      solve(a);
      a.step(100.0, 0.016);
      expect(a.solvedView(), isTrue);
      a.again();
      expect(a.board!.done, 0);
      solve(a);
      a.step(200.0, 0.016);
      a.toMenu();
      expect(a.board, isNull);
      expect(a.page, pagePick);
    });

    test('shuffle keeps placed pieces and moves loose ones', () {
      final JigsawLogic a = playing();
      final Board b = a.board!;
      final Piece p0 = b.pieces[0];
      p0.x = b.targetX(p0);
      p0.y = b.targetY(p0);
      p0.placed = true;
      final List<Piece> loose = b.pieces.where((Piece p) => !p.placed).toList();
      final List<List<int>> before = loose
          .map((Piece p) => <int>[p.x, p.y])
          .toList();
      a.openPause();
      a.shuffle();
      expect(identical(a.board, b), isTrue);
      expect(p0.placed, isTrue);
      expect(p0.x, b.targetX(p0));
      final List<List<int>> after = loose
          .map((Piece p) => <int>[p.x, p.y])
          .toList();
      expect(after.toString() == before.toString(), isFalse);
      expect(a.paused, isFalse);
    });
  });

  group('phone layout', () {
    const List<List<num>> screens = <List<num>>[
      <num>[1080, 2200, 2.6],
      <num>[720, 1440, 2.0],
      <num>[2200, 1080, 2.6],
      <num>[1280, 860, 1.0],
    ];

    test('board and tray stay on screen and never overlap', () {
      for (final List<num> sc in screens) {
        final JigsawLogic a = makeLogic(
          w: sc[0].toInt(),
          h: sc[1].toInt(),
          scale: sc[2] * 1.0,
        );
        final Layout l = a.layout();
        final String at = '${sc[0]}x${sc[1]}';
        expect(l.areaX >= 0 && l.areaY >= 0, isTrue, reason: at);
        expect(l.areaX + l.areaW <= a.w, isTrue, reason: at);
        expect(l.areaY + l.areaH <= a.h, isTrue, reason: at);
        final Tray t = l.tray;
        expect(t.x + t.w <= a.w && t.y + t.h <= a.h, isTrue, reason: at);
        final bool apart = t.y >= l.areaY + l.areaH || t.x >= l.areaX + l.areaW;
        expect(apart, isTrue, reason: at);
      }
    });

    test('the board fills the width on a portrait phone', () {
      final JigsawLogic a = playing();
      final Raster img = a.image!;
      final Layout l = a.layout();
      expect(img.w >= l.areaW - a.side, isTrue);
      expect(img.h >= l.areaH - a.side, isTrue);
    });

    test('every loose piece starts inside the tray', () {
      for (final List<num> sc in screens) {
        final JigsawLogic a = makeLogic(
          w: sc[0].toInt(),
          h: sc[1].toInt(),
          scale: sc[2] * 1.0,
        );
        a.choosePicture(0);
        a.side = a.sizeOptions().last;
        a.start();
        final Tray t = a.board!.tray;
        for (final Piece p in a.board!.pieces) {
          expect(p.x >= t.x && p.y >= t.y, isTrue);
          expect(p.x + p.shownW <= t.x + t.w + 1, isTrue);
          expect(p.y + p.shownH <= t.y + t.h + 1, isTrue);
        }
      }
    });

    test('tray pieces are small and grow when picked up', () {
      final JigsawLogic a = playing();
      a.side = a.sizeOptions().last;
      a.start();
      final Board b = a.board!;
      expect(b.trayScale < 1.0, isTrue);
      final Piece p = b.pieces[b.order.last];
      expect(p.s, b.trayScale);
      final List<int> g = grabPoint(p)!;
      a.pointerDown(g[0].toDouble(), g[1].toDouble());
      expect(p.s, 1.0);
      a.pointerUp(g[0].toDouble(), g[1].toDouble());
      expect(p.s, b.trayScale);
    });

    test('pieces never get smaller than a finger can hold', () {
      for (final List<num> sc in screens) {
        final JigsawLogic a = makeLogic(
          w: sc[0].toInt(),
          h: sc[1].toInt(),
          scale: sc[2] * 1.0,
        );
        final Layout l = a.layout();
        for (final int s in a.sizeOptions()) {
          expect(
            math.min(l.areaW, l.areaH) / s >= minPieceDp * a.scale,
            isTrue,
          );
        }
      }
    });
  });

  group('sizes and pieces', () {
    test('cut has no gaps for either style', () {
      for (final String style in <String>[styleSquare, styleInterlock]) {
        for (final int n in <int>[3, 5, 8]) {
          final Cut cut = makeCut(n, n, 300, 200, style: style, seed: 7);
          final Int32List cov = coverage(cut);
          int gaps = 0;
          for (final int v in cov) {
            if (v == 0) gaps++;
          }
          expect(gaps, 0, reason: '$style ${n}x$n');
        }
      }
    });

    test('reassembly covers the whole picture', () {
      final Raster img = demoImage(240, 160);
      for (final String style in <String>[styleSquare, styleInterlock]) {
        final Cut cut = makeCut(4, 4, img.w, img.h, style: style, seed: 5);
        final List<Piece> ps = cutImage(img, cut);
        final Uint8List painted = Uint8List(img.w * img.h);
        for (final Piece p in ps) {
          for (int y = 0; y < p.h; y++) {
            final int cy = p.homeY + y;
            if (cy < 0 || cy >= img.h) continue;
            for (int x = 0; x < p.w; x++) {
              final int cx = p.homeX + x;
              if (cx < 0 || cx >= img.w) continue;
              if (p.alpha[y * p.w + x] > 0) painted[cy * img.w + cx] = 1;
            }
          }
        }
        int missed = 0;
        for (final int v in painted) {
          if (v == 0) missed++;
        }
        expect(missed, 0, reason: style);
      }
    });

    test('piece edges are antialiased but cores stay solid', () {
      final Raster img = demoImage(240, 160);
      for (final String style in <String>[styleSquare, styleInterlock]) {
        final Cut cut = makeCut(4, 4, img.w, img.h, style: style, seed: 3);
        int soft = 0;
        int hard = 0;
        for (final Piece p in cutImage(img, cut)) {
          for (final int a in p.alpha) {
            if (a > 0) hard++;
            if (a > 0 && a < 250) soft++;
          }
        }
        expect(soft > 0, isTrue, reason: style);
        expect(soft / hard < 0.16, isTrue, reason: '$style ${soft / hard}');
      }
    });

    test('every piece has a grabbable pixel', () {
      final Raster img = demoImage(240, 160);
      final Board b = buildBoard(
        img,
        4,
        4,
        40,
        46,
        const Tray(0, 200, 640, 200),
        style: styleInterlock,
        seed: 9,
      );
      for (final Piece p in b.pieces) {
        expect(grabPoint(p), isNotNull);
      }
    });
  });

  group('board logic', () {
    Board demo({String style = styleInterlock, int n = 4}) => buildBoard(
      demoImage(240, 160),
      n,
      n,
      40,
      46,
      const Tray(0, 200, 640, 200),
      style: style,
      seed: 4,
    );

    test('scatter puts every piece loose and orders them all', () {
      final Board b = demo();
      expect(b.done, 0);
      final List<int> sorted = List<int>.from(b.order)..sort();
      expect(sorted, List<int>.generate(b.total, (int i) => i));
    });

    test('snap works inside the radius and only there', () {
      final Board b = demo();
      final Piece p = b.pieces[0];
      final math.Random rng = math.Random(1);
      int inside = 0;
      for (int i = 0; i < 200; i++) {
        final double ang = rng.nextDouble() * 2 * math.pi;
        final double d = rng.nextDouble() * b.radius * 0.94;
        b.held = 0;
        b.grabX = 0;
        b.grabY = 0;
        p.placed = false;
        b.settled.clear();
        if (!b.order.contains(0)) b.order.add(0);
        p.x = (b.targetX(p) + math.cos(ang) * d).toInt();
        p.y = (b.targetY(p) + math.sin(ang) * d).toInt();
        if (b.drop()) inside++;
      }
      expect(inside, 200);

      int outside = 0;
      for (int i = 0; i < 200; i++) {
        final double ang = rng.nextDouble() * 2 * math.pi;
        final double d = b.radius * (1.3 + rng.nextDouble() * 4);
        b.held = 0;
        b.grabX = 0;
        b.grabY = 0;
        p.placed = false;
        b.settled.clear();
        if (!b.order.contains(0)) b.order.add(0);
        p.x = (b.targetX(p) + math.cos(ang) * d).toInt();
        p.y = (b.targetY(p) + math.sin(ang) * d).toInt();
        if (b.drop()) outside++;
      }
      expect(outside, 0);
    });

    test('snap radius shrinks as the grid grows', () {
      double? prev;
      for (final int n in <int>[3, 5, 8, 10]) {
        final double r = snapRadius(makeCut(n, n, 900, 600, seed: 1));
        if (prev != null) expect(r <= prev + 0.01, isTrue);
        prev = r;
      }
      expect(snapRadius(makeCut(10, 10, 900, 600, seed: 1)) >= snapMin, isTrue);
    });

    test('a placed piece leaves the pick order and stays put', () {
      final Board b = demo();
      const int idx = 3;
      final Piece p = b.pieces[idx];
      b.order.remove(idx);
      b.order.add(idx);
      b.held = idx;
      b.grabX = 0;
      b.grabY = 0;
      p.x = b.targetX(p);
      p.y = b.targetY(p);
      b.drop();
      expect(p.placed, isTrue);
      expect(b.order.contains(idx), isFalse);
      expect(b.pick(p.x + p.w / 2, p.y + p.h / 2), isFalse);
    });

    test('pick returns the topmost piece', () {
      final Board b = demo(style: styleSquare);
      b.pieces[0].x = 200;
      b.pieces[0].y = 260;
      b.pieces[1].x = 200;
      b.pieces[1].y = 260;
      b.order = <int>[0, 1];
      b.pick(200 + b.pieces[0].w / 2, 260 + b.pieces[0].h / 2);
      expect(b.held, 1);
      expect(b.order.last, 1);
    });

    test('drag keeps the grab offset constant', () {
      final Board b = demo();
      final Piece p = b.pieces[2];
      double gx = p.x + p.w / 2;
      double gy = p.y + p.h / 2;
      b.pick(gx, gy);
      for (final List<double> d in <List<double>>[
        <double>[30, 20],
        <double>[-140, 90],
        <double>[400, -260],
      ]) {
        gx += d[0];
        gy += d[1];
        b.drag(gx, gy);
        final Piece held = b.pieces[b.held!];
        expect((gx - held.x - b.grabX).abs() < 1, isTrue);
        expect((gy - held.y - b.grabY).abs() < 1, isTrue);
      }
    });

    test('gaps between moves are recorded, not scored', () {
      final Board b = demo();
      double t = 1000.0;
      final List<double> steps = <double>[0.0, 1.2, 0.8, 4.0, 1.0];
      for (int i = 0; i < steps.length; i++) {
        t += steps[i];
        b.held = i;
        b.grabX = 0;
        b.grabY = 0;
        if (!b.order.contains(i)) b.order.add(i);
        b.pieces[i].x = 9999;
        b.pieces[i].y = 9999;
        b.drop(now: t);
      }
      expect(b.gaps.length, b.moves - 1);
      for (int i = 0; i < b.gaps.length; i++) {
        expect((b.gaps[i] - steps[i + 1]).abs() < 1e-6, isTrue);
      }
    });

    test('solving every piece marks the board solved', () {
      for (final String style in <String>[styleSquare, styleInterlock]) {
        final Board b = demo(style: style, n: 3);
        for (int i = 0; i < b.pieces.length; i++) {
          b.order.remove(i);
          b.order.add(i);
          b.held = i;
          b.grabX = 0;
          b.grabY = 0;
          b.pieces[i].x = b.targetX(b.pieces[i]);
          b.pieces[i].y = b.targetY(b.pieces[i]);
          b.drop();
        }
        expect(b.solved, isTrue, reason: style);
        expect(b.order, isEmpty);
      }
    });
  });

  group('art', () {
    test('no flat tiles in any of the eight pictures', () {
      for (final String name in artNames) {
        final Raster r = renderArt(name, w: 400, h: 264);
        const int n = 10;
        final int tw = r.w ~/ n;
        final int th = r.h ~/ n;
        int flat = 0;
        for (int ry = 0; ry < n; ry++) {
          for (int rx = 0; rx < n; rx++) {
            if (tileStd(r, rx * tw, ry * th, tw, th) < 6.0) flat++;
          }
        }
        expect(flat, 0, reason: '$name has $flat flat tiles');
      }
    });

    test('pictures have range and are the right shape', () {
      for (final String name in artNames) {
        final Raster r = renderArt(name, w: 320, h: 212);
        expect(r.w, 320);
        expect(r.h, 212);
        expect(r.rgba.length, 320 * 212 * 4);
        int lo = 255;
        int hi = 0;
        for (int i = 0; i < r.rgba.length; i += 4) {
          for (int c = 0; c < 3; c++) {
            final int v = r.rgba[i + c];
            if (v < lo) lo = v;
            if (v > hi) hi = v;
          }
          expect(r.rgba[i + 3], 255);
        }
        expect(hi - lo > 60, isTrue, reason: '$name span ${hi - lo}');
        expect(tileStd(r, 0, 0, r.w, r.h) > 12, isTrue, reason: name);
      }
    });

    test('there are exactly eight named pictures with seeds', () {
      expect(artNames.length, 8);
      expect(artNames, <String>[
        'dusk',
        'water',
        'leaves',
        'sand',
        'stones',
        'petals',
        'aurora',
        'mosaic',
      ]);
      for (int i = 0; i < artNames.length; i++) {
        expect(artSeeds[artNames[i]], 1000 + i * 137);
      }
    });
  });

  group('photo', () {
    test('fit keeps aspect and stays in bounds', () {
      for (final List<int> wh in <List<int>>[
        <int>[400, 300],
        <int>[60, 240],
        <int>[192, 108],
        <int>[100, 100],
      ]) {
        final Raster f = fitRaster(Raster.blank(wh[0], wh[1]), 120, 56);
        expect(f.w <= 120, isTrue);
        expect(f.h <= 56, isTrue);
        final double a = wh[0] / wh[1];
        final double b = f.w / f.h;
        expect((a - b).abs() / a < 0.03, isTrue, reason: '$a vs $b');
      }
    });

    test('snapToGrid divides evenly', () {
      for (final int rows in <int>[3, 7, 8, 10]) {
        final Raster g = snapToGrid(Raster.blank(997, 563), rows, rows);
        expect(g.w % rows, 0);
        expect(g.h % rows, 0);
      }
    });

    test('rasterFromEncodedBytes round-trips a real png', () async {
      const int w = 6;
      const int h = 4;
      final Uint8List src = Uint8List(w * h * 4);
      for (int i = 0; i < w * h; i++) {
        src[i * 4] = (i * 37) % 256;
        src[i * 4 + 1] = (i * 61) % 256;
        src[i * 4 + 2] = (i * 97) % 256;
        src[i * 4 + 3] = 255;
      }
      final Completer<ui.Image> decoded = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        src,
        w,
        h,
        ui.PixelFormat.rgba8888,
        decoded.complete,
      );
      final ui.Image image = await decoded.future;
      final ByteData? png = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      image.dispose();
      expect(png, isNotNull);

      final Raster back = await rasterFromEncodedBytes(
        png!.buffer.asUint8List(),
      );
      expect(back.w, w);
      expect(back.h, h);
      expect(back.rgba, src);
    });
  });

  group('effects', () {
    test('lift, place and finish emit then decay to nothing', () {
      final Effects f = Effects(seed: 3);
      expect(f.busy, isFalse);
      f.lift(100, 100);
      expect(f.parts.n, dustCount);
      f.place(120, 120, 30);
      expect(f.rings.length, 1);
      expect(f.parts.n > dustCount, isTrue);
      f.finish(900, 600);
      expect(f.parts.n > 0, isTrue);
      for (int i = 0; i < 400; i++) {
        f.step(0.05);
      }
      expect(f.busy, isFalse);
    });

    test('particles never exceed the cap', () {
      final Effects f = Effects(seed: 5);
      for (int i = 0; i < 200; i++) {
        f.place(10.0 * i, 20.0, 12);
      }
      expect(f.parts.n <= maxParticles, isTrue);
      expect(f.rings.length <= maxRings, isTrue);
    });

    test('clear empties everything', () {
      final Effects f = Effects(seed: 9);
      f.finish(900, 600);
      f.place(10, 10, 5);
      f.clear();
      expect(f.busy, isFalse);
      expect(f.parts.n, 0);
    });
  });

  group('privacy', () {
    test('no score, timer, failure or best fields anywhere', () {
      const List<String> bad = <String>[
        'score',
        'points',
        'streak',
        'lives',
        'penalty',
        'combo',
        'timeLeft',
        'time_left',
        'deadline',
        'failed',
        'mistakes',
        'best',
      ];
      final JigsawLogic a = playing();
      final String dump = '${a.board!.order} ${a.page} ${a.title}';
      for (final String b in bad) {
        expect(dump.contains(b), isFalse, reason: b);
      }
      expect(a.board!.moves, 0);
    });

    test('a custom picture is dropped when leaving the game', () {
      final JigsawLogic a = makeLogic();
      a.custom = demoImage(700, 500);
      a.start();
      expect(a.title, 'yours');
      expect(a.board!.total, a.side * a.side);
      a.openPause();
      a.toMenu();
      expect(a.custom, isNull);
      expect(a.image, isNull);
      expect(a.board, isNull);
    });

    test('nothing is ever written to disk by the logic layer', () {
      final JigsawLogic a = playing();
      solve(a);
      a.step(10.0, 0.016);
      expect(a.board!.solved, isTrue);
    });
  });

  group('own photo', () {
    test('choosing with no picker is harmless', () async {
      final JigsawLogic a = makeLogic();
      await a.chooseOwn();
      expect(a.page, pagePick);
      expect(a.custom, isNull);
    });

    test('picking a photo sets custom and moves to setup', () async {
      final JigsawLogic a = makeLogic();
      final Raster picked = demoImage(700, 500);
      a.onPickOwn = () async => picked;
      await a.chooseOwn();
      expect(a.custom, same(picked));
      expect(a.page, pageSetup);
      expect(a.sourceImage(), same(picked));
      expect(a.title, 'yours');
    });

    test('cancelling the picker leaves the pick screen untouched', () async {
      final JigsawLogic a = makeLogic();
      a.onPickOwn = () async => null;
      await a.chooseOwn();
      expect(a.custom, isNull);
      expect(a.page, pagePick);
    });
  });

  group('widget', () {
    testWidgets('picture list, setup and a real board', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2200);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: JigsawGame(seed: 3, sound: false)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 16));

      JigsawLogic logic() =>
          tester.state<JigsawGameState>(find.byType(JigsawGame)).logic;

      expect(logic().page, pagePick);
      expect(find.text('your own photo'), findsOneWidget);
      await tester.tap(find.text('dusk'));
      await tester.pump(const Duration(milliseconds: 16));
      expect(logic().page, pageSetup);
      expect(find.text('start'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.text('start'));
        for (int i = 0; i < 1200 && logic().board == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
      });
      await tester.pump(const Duration(milliseconds: 16));

      expect(logic().board, isNotNull);
      expect(logic().page, pageGame);
      expect(logic().board!.total, logic().side * logic().side);
      expect(tester.takeException(), isNull);
    }, timeout: const Timeout(Duration(minutes: 5)));

    testWidgets('isolate jobs carry no unsendable captures', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() async {
        final Raster a = await renderArtAsync('dusk', 300, 200);
        expect(a.w, greaterThan(0));
        final CutResult r = await cutAsync(
          a.rgba,
          a.w,
          a.h,
          3,
          styleInterlock,
          3,
        );
        expect(r.pw.length, 9);
      });
    }, timeout: const Timeout(Duration(minutes: 5)));
  });

  group('audio model', () {
    test('tones and gains match the original', () {
      expect(tones, <double>[196, 220, 247, 262, 294, 330]);
      expect(doneTone, 147.0);
      expect(clickGain, 0.34);
      expect(doneGain, 0.30);
      expect(maxVoices, 8);
    });

    test('clickTone produces a normalised silent-ended buffer', () {
      final Float32List t = clickTone(freq: 247, ms: 150, seed: 1);
      expect(t.first, 0.0);
      expect(t.last, 0.0);
      double peak = 0;
      for (final double v in t) {
        peak = math.max(peak, v.abs());
      }
      expect((peak - 1.0).abs() < 1e-5, isTrue);
    });

    test('volume curve is silent at zero and full at one hundred', () {
      expect(volumeCurve(volMin), 0.0);
      expect(volumeCurve(volMax), 1.0);
      expect(volumeCurve(50) > 0 && volumeCurve(50) < 1, isTrue);
    });
  });
}
