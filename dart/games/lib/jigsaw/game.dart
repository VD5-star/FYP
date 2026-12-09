import 'dart:async';
import 'dart:isolate';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/paint.dart';
import '../core/synth.dart';
import '../core/ui.dart';
import 'audio.dart';
import 'board.dart';
import 'draw.dart';
import 'logic.dart';
import 'own_photo.dart';
import 'pieces.dart';
import 'raster.dart';
import 'screens.dart';

class ArtRequest {
  const ArtRequest(this.name, this.w, this.h);
  final String name;
  final int w;
  final int h;
}

class ArtResult {
  const ArtResult(this.w, this.h, this.rgba);
  final int w;
  final int h;
  final Uint8List rgba;
}

ArtResult renderArtJob(ArtRequest req) {
  final Raster r = defaultArtSource(req.name, req.w, req.h);
  return ArtResult(r.w, r.h, r.rgba);
}

Future<Raster> renderArtAsync(String name, int w, int h) async {
  final String n = name;
  final int aw = w;
  final int ah = h;
  final ArtResult r = await Isolate.run(
    () => renderArtJob(ArtRequest(n, aw, ah)),
  );
  return Raster(r.w, r.h, r.rgba);
}

class CutRequest {
  const CutRequest(this.rgba, this.w, this.h, this.side, this.style, this.seed);
  final Uint8List rgba;
  final int w;
  final int h;
  final int side;
  final String style;
  final int? seed;
}

class CutResult {
  const CutResult(
    this.rgba,
    this.w,
    this.h,
    this.sprites,
    this.alphas,
    this.pw,
    this.ph,
    this.homeX,
    this.homeY,
  );
  final Uint8List rgba;
  final int w;
  final int h;
  final List<Uint8List> sprites;
  final List<Uint8List> alphas;
  final List<int> pw;
  final List<int> ph;
  final List<int> homeX;
  final List<int> homeY;
}

Future<CutResult> cutAsync(
  Uint8List rgba,
  int w,
  int h,
  int side,
  String style,
  int? seed,
) {
  return Isolate.run(() => cutJob(CutRequest(rgba, w, h, side, style, seed)));
}

CutResult cutJob(CutRequest r) {
  final Raster img = Raster(r.w, r.h, r.rgba);
  final Cut cut = makeCut(
    r.side,
    r.side,
    img.w,
    img.h,
    style: r.style,
    seed: r.seed,
  );
  final List<Piece> ps = cutImage(img, cut);
  return CutResult(
    img.rgba,
    img.w,
    img.h,
    ps.map((Piece p) => p.sprite.rgba).toList(),
    ps.map((Piece p) => p.alpha).toList(),
    ps.map((Piece p) => p.w).toList(),
    ps.map((Piece p) => p.h).toList(),
    ps.map((Piece p) => p.homeX).toList(),
    ps.map((Piece p) => p.homeY).toList(),
  );
}

class JigsawGame extends StatefulWidget {
  const JigsawGame({
    super.key,
    this.seed,
    this.sound = true,
    this.onExit,
    this.onDone,
    this.onReady,
  });

  final int? seed;
  final bool sound;
  final VoidCallback? onExit;
  final ValueChanged<String>? onDone;
  final VoidCallback? onReady;

  @override
  State<JigsawGame> createState() => JigsawGameState();
}

class JigsawGameState extends State<JigsawGame>
    with SingleTickerProviderStateMixin {
  late final JigsawLogic logic;
  late final Ticker _ticker;
  final ValueNotifier<int> _tick = ValueNotifier<int>(0);

  JigsawAudio? audio;
  List<PieceArt?> pieceArt = <PieceArt?>[];
  ui.Image? reference;
  ui.Image? ownThumb;
  final Map<String, ui.Image> thumbs = <String, ui.Image>{};
  int _boardStamp = 0;
  double _last = 0.0;
  bool building = false;
  bool _doneShown = false;

  @override
  void initState() {
    super.initState();
    logic = JigsawLogic(seed: widget.seed);
    logic.onChange = () {
      if (mounted) setState(() {});
    };
    logic.onPlaceSound = (double f, double pan) =>
        audio?.place(doneFrac: f, pan: pan);
    logic.onDoneSound = () => audio?.done();
    logic.onStart = _startAsync;
    logic.onPickOwn = pickOwnPhoto;
    _ticker = createTicker(_frame)..start();
    if (widget.sound) _initAudio();
    _buildThumbs();
  }

  Future<void> _startAsync() async {
    if (building) return;
    setState(() => building = true);
    final Layout l = logic.layout();
    final int side = logic.side;
    final String style = logic.style;
    final int? seed = widget.seed;
    try {
      Raster src;
      final Raster? c = logic.custom;
      if (c != null) {
        logic.title = 'yours';
        src = c;
      } else {
        final String name = logic.names[logic.pick];
        logic.title = name;
        src = logic.artReady(name, l.areaW, l.areaH)
            ? logic.artAt(name, l.areaW, l.areaH)
            : await renderArtAsync(name, l.areaW, l.areaH);
        logic.cacheArt(name, l.areaW, l.areaH, src);
      }
      final Raster fitted = logic.fitForCut(src);
      final CutResult r = await cutAsync(
        fitted.rgba,
        fitted.w,
        fitted.h,
        side,
        style,
        seed,
      );
      if (!mounted) return;
      final Raster img = Raster(r.w, r.h, r.rgba);
      final List<Piece> ps = <Piece>[];
      for (int i = 0; i < r.pw.length; i++) {
        ps.add(
          Piece(
            row: i ~/ side,
            col: i % side,
            sprite: Raster(r.pw[i], r.ph[i], r.sprites[i]),
            alpha: r.alphas[i],
            homeX: r.homeX[i],
            homeY: r.homeY[i],
          ),
        );
      }
      final Cut cut = makeCut(
        side,
        side,
        img.w,
        img.h,
        style: style,
        seed: seed,
      );
      final Board b = Board(
        cut: cut,
        pieces: ps,
        originX: logic.originX(img),
        originY: logic.originY(img),
        tray: l.tray,
        trayScale: logic.trayScaleFor(img, side),
      );
      b.scatter(seed: seed);
      _doneShown = false;
      logic.startWith(img, b);
      await _syncBoard();
    } finally {
      if (mounted) setState(() => building = false);
    }
  }

  Future<void> _initAudio() async {
    final JigsawAudio a = JigsawAudio(seed: widget.seed ?? 0);
    await a.load();
    a.setVolume(volDefault);
    if (mounted) audio = a;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _tick.dispose();
    audio?.dispose();
    for (final PieceArt? p in pieceArt) {
      p?.image.dispose();
    }
    reference?.dispose();
    ownThumb?.dispose();
    for (final ui.Image i in thumbs.values) {
      i.dispose();
    }
    super.dispose();
  }

  void _frame(Duration d) {
    final double now = d.inMicroseconds / 1000000.0;
    final double dt = _last == 0.0 ? 0.0 : now - _last;
    _last = now;
    logic.step(now, dt);
    if (logic.solvedView() && !_doneShown) {
      _doneShown = true;
      widget.onDone?.call('${logic.board?.total ?? 0}-piece picture');
      setState(() {});
    }
    if (logic.page == pageGame) _tick.value = _tick.value + 1;
  }

  Future<void> _buildThumbs() async {
    for (final String n in logic.names) {
      if (thumbs.containsKey(n)) continue;
      final Raster r = await renderArtAsync(n, 720, 480);
      final ui.Image img = await imageFromPixels(r.rgba, r.w, r.h);
      if (!mounted) {
        img.dispose();
        return;
      }
      setState(() => thumbs[n] = img);
    }
    widget.onReady?.call();
  }

  Future<void> _syncBoard() async {
    final Board? b = logic.board;
    final int stamp = identityHashCode(b);
    if (stamp == _boardStamp) return;
    _boardStamp = stamp;
    for (final PieceArt? p in pieceArt) {
      p?.image.dispose();
    }
    pieceArt = <PieceArt?>[];
    reference?.dispose();
    reference = null;
    if (b == null) return;

    final Raster? img = logic.image;
    if (img != null) {
      reference = await imageFromPixels(img.rgba, img.w, img.h);
    }
    final List<PieceArt?> made = List<PieceArt?>.filled(b.pieces.length, null);
    for (int i = 0; i < b.pieces.length; i++) {
      final Piece p = b.pieces[i];
      final Uint8List rgba = Uint8List(p.w * p.h * 4);
      for (int k = 0; k < p.w * p.h; k++) {
        final int a = p.alpha[k];
        rgba[k * 4] = (p.sprite.rgba[k * 4] * a + 127) ~/ 255;
        rgba[k * 4 + 1] = (p.sprite.rgba[k * 4 + 1] * a + 127) ~/ 255;
        rgba[k * 4 + 2] = (p.sprite.rgba[k * 4 + 2] * a + 127) ~/ 255;
        rgba[k * 4 + 3] = a;
      }
      made[i] = PieceArt(await imageFromPixels(rgba, p.w, p.h), p.w, p.h);
    }
    if (!mounted) {
      for (final PieceArt? p in made) {
        p?.image.dispose();
      }
      return;
    }
    setState(() => pieceArt = made);
  }

  Future<void> _pickOwn() async {
    await logic.chooseOwn();
    final Raster? c = logic.custom;
    if (c == null) return;
    final ui.Image img = await imageFromPixels(c.rgba, c.w, c.h);
    if (!mounted) {
      img.dispose();
      return;
    }
    ownThumb?.dispose();
    setState(() => ownThumb = img);
  }

  void _go(VoidCallback f) {
    setState(f);
    _syncBoard();
  }

  Future<void> _pause() async {
    setState(logic.openPause);
    final String? key = await showActionSheet(
      context,
      jigsawLook,
      'paused',
      const <SheetAction>[
        SheetAction(
          'resume',
          'keep going',
          Icons.play_arrow_rounded,
          lead: true,
        ),
        SheetAction('shuffle', 'tidy the loose pieces', Icons.shuffle_rounded),
        SheetAction('again', 'start over', Icons.refresh_rounded),
        SheetAction(
          'home',
          'game menu',
          Icons.photo_library_outlined,
        ),
        SheetAction('quit', 'back to chat', Icons.forum_outlined),
      ],
    );
    if (!mounted) return;
    if (key == 'shuffle') {
      setState(logic.shuffle);
    } else if (key == 'again') {
      logic.closePause();
      logic.again();
    } else if (key == 'home') {
      _go(logic.toMenu);
    } else if (key == 'quit') {
      widget.onExit?.call();
    } else {
      setState(logic.closePause);
    }
  }

  void _onBack() {
    if (logic.page == pageSetup) {
      _go(logic.toMenu);
    } else if (logic.page == pageGame && !logic.solvedView()) {
      _pause();
    } else if (logic.page == pageGame) {
      _go(logic.toMenu);
    }
  }

  Offset _phys(Offset o) => o * (logic.scale / logic.view);

  @override
  Widget build(BuildContext context) {
    final double dpr = MediaQuery.devicePixelRatioOf(context);
    return PopScope(
      canPop: logic.page == pagePick,
      onPopInvokedWithResult: (bool did, Object? _) {
        if (!did) _onBack();
      },
      child: Backdrop(
        look: jigsawLook,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints c) {
            logic.resize(
              (c.maxWidth * dpr).round(),
              (c.maxHeight * dpr).round(),
              dpr: dpr,
            );
            if (logic.page == pagePick) return _pickScreen();
            if (logic.page == pageSetup) return _setupScreen(c);
            return _gameScreen(c);
          },
        ),
      ),
    );
  }

  Widget _pickScreen() {
    return CustomScrollView(
      slivers: <Widget>[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 16, 6),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'puzzle',
                    style: TextStyle(
                      color: jigsawLook.text,
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                RoundIcon(
                  key: const Key('back-to-chat'),
                  look: jigsawLook,
                  icon: Icons.forum_outlined,
                  onTap: () => widget.onExit?.call(),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            child: Text(
              'pick a picture',
              style: TextStyle(color: jigsawLook.faint, fontSize: 16),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          sliver: SliverToBoxAdapter(child: OwnPhotoCard(onTap: _pickOwn)),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 440,
              childAspectRatio: 3 / 2,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
            ),
            itemCount: logic.names.length,
            itemBuilder: (BuildContext context, int i) {
              final String n = logic.names[i];
              return PictureCard(
                key: ValueKey<String>(n),
                image: thumbs[n],
                label: n,
                onTap: () => _go(() => logic.choosePicture(i)),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _setupScreen(BoxConstraints c) {
    final Layout l = logic.layout();
    final List<int> opts = logic.sizeOptions();
    final int side = logic.side;
    final List<String> words = pieceShape(side * side);
    final bool own = logic.custom != null;
    final ui.Image? preview = own ? ownThumb : thumbs[logic.names[logic.pick]];
    final bool wide = c.maxWidth > c.maxHeight;
    final double panelW = wide
        ? (c.maxWidth * 0.48).clamp(320.0, 460.0)
        : c.maxWidth;
    final double chipW = (panelW - 40 - 30) / 4;
    final Widget picture = ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: l.areaW / l.areaH,
        child: preview == null
            ? ColoredBox(color: jigsawLook.surface)
            : RawImage(
                image: preview,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
              ),
      ),
    );
    final List<Widget> options = <Widget>[
      SectionLabel('PIECES', look: jigsawLook),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: <Widget>[
          for (final int s in opts)
            SizedBox(
              width: chipW,
              child: ChoiceTile(
                look: jigsawLook,
                title: '${s * s}',
                selected: s == side,
                onTap: () => setState(() => logic.side = s),
              ),
            ),
        ],
      ),
      const SizedBox(height: 10),
      Text(
        '${words[0]}, ${words[1]}',
        style: TextStyle(color: jigsawLook.dim, fontSize: 15),
      ),
      const SizedBox(height: 24),
      SectionLabel('EDGES', look: jigsawLook),
      Row(
        children: <Widget>[
          Expanded(
            child: ChoiceTile(
              look: jigsawLook,
              icon: Icons.grid_view_rounded,
              title: 'straight',
              subtitle: 'plain squares',
              selected: logic.style == styleSquare,
              onTap: () => setState(() => logic.style = styleSquare),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ChoiceTile(
              look: jigsawLook,
              icon: Icons.extension_rounded,
              title: 'interlocking',
              subtitle: 'tabs that hook',
              selected: logic.style == styleInterlock,
              onTap: () => setState(() => logic.style = styleInterlock),
            ),
          ),
        ],
      ),
    ];
    final Widget start = Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: BigButton(
        look: jigsawLook,
        label: 'start',
        busy: building,
        onTap: logic.again,
      ),
    );
    final Widget bar = TopBar(
      look: jigsawLook,
      title: own ? 'your photo' : logic.names[logic.pick],
      onBack: () => _go(logic.toMenu),
    );
    if (wide) {
      return Column(
        children: <Widget>[
          bar,
          Expanded(
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 8, 20),
                    child: Center(child: picture),
                  ),
                ),
                SizedBox(
                  width: panelW,
                  child: Column(
                    children: <Widget>[
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                          children: options,
                        ),
                      ),
                      start,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }
    return Column(
      children: <Widget>[
        bar,
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            children: <Widget>[
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: c.maxHeight * 0.30),
                  child: picture,
                ),
              ),
              const SizedBox(height: 24),
              ...options,
            ],
          ),
        ),
        start,
      ],
    );
  }

  Widget _gameScreen(BoxConstraints c) {
    final Board? b = logic.board;
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (PointerDownEvent e) {
              final Offset p = _phys(e.localPosition);
              logic.pointerDown(p.dx, p.dy);
            },
            onPointerMove: (PointerMoveEvent e) {
              final Offset p = _phys(e.localPosition);
              logic.pointerMove(p.dx, p.dy);
            },
            onPointerUp: (PointerUpEvent e) {
              final Offset p = _phys(e.localPosition);
              logic.pointerUp(p.dx, p.dy);
              setState(() {});
            },
            onPointerCancel: (PointerCancelEvent e) {
              final Offset p = _phys(e.localPosition);
              logic.pointerUp(p.dx, p.dy);
            },
            child: CustomPaint(
              size: Size(c.maxWidth, c.maxHeight),
              painter: JigsawPainter(
                logic: logic,
                pieceArt: pieceArt,
                reference: reference,
                repaint: _tick,
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: TopBar(
            look: jigsawLook,
            title: b == null ? '' : '${b.done} of ${b.total}',
            trailing: logic.solvedView()
                ? null
                : RoundIcon(
                    look: jigsawLook,
                    icon: Icons.pause_rounded,
                    onTap: _pause,
                  ),
          ),
        ),
        if (logic.solvedView())
          Positioned.fill(
            child: DoneCard(
              busy: building,
              onAgain: logic.again,
              onPictures: () => _go(logic.toMenu),
            ),
          ),
      ],
    );
  }
}
