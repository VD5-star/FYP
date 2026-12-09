import 'package:flutter/material.dart';

import '../attend/draw.dart';
import '../attend/game.dart';
import '../jigsaw/draw.dart';
import '../jigsaw/game.dart';
import '../reach/draw.dart';
import '../reach/game.dart';
import 'ui.dart';

class GameEntry {
  const GameEntry(this.title, this.detail, this.icon, this.look, this.build);

  final String title;
  final String detail;
  final IconData icon;
  final Look look;
  final Widget Function(
    VoidCallback close,
    ValueChanged<String> done,
    VoidCallback ready,
  ) build;
}

final List<GameEntry> gameEntries = <GameEntry>[
  GameEntry(
    'Listen',
    'five sounds, one at a time',
    Icons.hearing_outlined,
    attendLook,
    (VoidCallback close, ValueChanged<String> done, VoidCallback ready) =>
        AttendGame(onExit: close, onDone: done, onReady: ready),
  ),
  GameEntry(
    'Puzzle',
    'put a picture back together',
    Icons.extension_outlined,
    jigsawLook,
    (VoidCallback close, ValueChanged<String> done, VoidCallback ready) =>
        JigsawGame(onExit: close, onDone: done, onReady: ready),
  ),
  GameEntry(
    'Move',
    'move your body to meet the targets',
    Icons.directions_run_outlined,
    reachLook,
    (VoidCallback close, ValueChanged<String> done, VoidCallback ready) =>
        ReachGame(onClose: close, onDone: done, onReady: ready),
  ),
];

class GameRun {
  GameRun(this.title) : started = DateTime.now();

  final String title;
  final DateTime started;
  bool finished = false;
  String detail = '';

  int get seconds => DateTime.now().difference(started).inSeconds;
}

class GamePage extends StatefulWidget {
  const GamePage({super.key, required this.entry, this.run});

  final GameEntry entry;
  final GameRun? run;

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  bool _ready = false;
  bool _shown = false;
  final DateTime _opened = DateTime.now();

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(seconds: 12), _show);
  }

  void _done(String detail) {
    final GameRun? r = widget.run;
    if (r == null) return;
    r.finished = true;
    r.detail = detail;
  }

  void _readyNow() {
    if (_ready) return;
    _ready = true;
    final int left = 900 - DateTime.now().difference(_opened).inMilliseconds;
    Future<void>.delayed(Duration(milliseconds: left < 0 ? 0 : left), _show);
  }

  void _show() {
    if (!mounted || _shown) return;
    setState(() => _shown = true);
  }

  @override
  Widget build(BuildContext context) {
    final Look look = widget.entry.look;
    return Scaffold(
      backgroundColor: look.bottom,
      body: SafeArea(
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: widget.entry.build(
                () => Navigator.of(context).pop(),
                _done,
                _readyNow,
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                ignoring: _shown,
                child: AnimatedOpacity(
                  opacity: _shown ? 0 : 1,
                  duration: const Duration(milliseconds: 420),
                  child: GameLoading(entry: widget.entry),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class GameLoading extends StatefulWidget {
  const GameLoading({super.key, required this.entry});

  final GameEntry entry;

  @override
  State<GameLoading> createState() => _GameLoadingState();
}

class _GameLoadingState extends State<GameLoading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Look look = widget.entry.look;
    return Container(
      key: const Key('game-loading'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[look.top, look.bottom],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ScaleTransition(
              scale: Tween<double>(begin: 0.9, end: 1.08).animate(
                CurvedAnimation(parent: _c, curve: Curves.easeInOut),
              ),
              child: Icon(widget.entry.icon, size: 72, color: look.text),
            ),
            const SizedBox(height: 18),
            Text(
              widget.entry.title,
              style: TextStyle(
                color: look.text,
                fontSize: 28,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'getting everything ready',
              style: TextStyle(color: look.faint, fontSize: 15),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: 140,
              child: LinearProgressIndicator(
                minHeight: 4,
                borderRadius: BorderRadius.circular(4),
                color: look.text,
                backgroundColor: look.faint.withValues(alpha: 0.25),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
