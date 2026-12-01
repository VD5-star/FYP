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
  final Widget Function(VoidCallback close) build;
}

final List<GameEntry> gameEntries = <GameEntry>[
  GameEntry(
    'Listen',
    'five sounds, one at a time',
    Icons.hearing_outlined,
    attendLook,
    (VoidCallback close) => AttendGame(onExit: close),
  ),
  GameEntry(
    'Puzzle',
    'put a picture back together',
    Icons.extension_outlined,
    jigsawLook,
    (VoidCallback close) => JigsawGame(onExit: close),
  ),
  GameEntry(
    'Move',
    'move your body to meet the targets',
    Icons.directions_run_outlined,
    reachLook,
    (VoidCallback close) => ReachGame(onClose: close),
  ),
];

class GamePage extends StatelessWidget {
  const GamePage({super.key, required this.entry});

  final GameEntry entry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: entry.look.bottom,
      body: SafeArea(
        child: entry.build(() => Navigator.of(context).pop()),
      ),
    );
  }
}
