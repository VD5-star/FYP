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
  final Widget Function(VoidCallback close, ValueChanged<String> done) build;
}

final List<GameEntry> gameEntries = <GameEntry>[
  GameEntry(
    'Listen',
    'five sounds, one at a time',
    Icons.hearing_outlined,
    attendLook,
    (VoidCallback close, ValueChanged<String> done) =>
        AttendGame(onExit: close, onDone: done),
  ),
  GameEntry(
    'Puzzle',
    'put a picture back together',
    Icons.extension_outlined,
    jigsawLook,
    (VoidCallback close, ValueChanged<String> done) =>
        JigsawGame(onExit: close, onDone: done),
  ),
  GameEntry(
    'Move',
    'move your body to meet the targets',
    Icons.directions_run_outlined,
    reachLook,
    (VoidCallback close, ValueChanged<String> done) =>
        ReachGame(onClose: close, onDone: done),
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
  void _done(String detail) {
    final GameRun? r = widget.run;
    if (r == null) return;
    r.finished = true;
    r.detail = detail;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: widget.entry.look.bottom,
      body: SafeArea(
        child: widget.entry.build(() => Navigator.of(context).pop(), _done),
      ),
    );
  }
}
