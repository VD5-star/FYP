import 'package:flutter/material.dart';

import '../../core/shell.dart';
import 'face.dart';
import 'music.dart';
import 'palette.dart';

Future<GameRun> openGame(BuildContext context, GameEntry e) async {
  final NavigatorState nav = Navigator.of(context);
  await Player.instance.release();
  await FaceWatch.instance.stop();
  final GameRun run = GameRun(e.title);
  await nav.push(
    MaterialPageRoute<void>(builder: (_) => GamePage(entry: e, run: run)),
  );
  await FaceWatch.instance.start();
  return run;
}

class GamesMenu extends StatelessWidget {
  const GamesMenu({super.key, this.onPlayed});

  final ValueChanged<GameRun>? onPlayed;

  Future<void> _open(BuildContext context, GameEntry e) async {
    final ScaffoldState? s = Scaffold.maybeOf(context);
    if (s != null && s.isEndDrawerOpen) s.closeEndDrawer();
    final GameRun run = await openGame(context, e);
    onPlayed?.call(run);
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    return Drawer(
      width: 132,
      backgroundColor: p.base,
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
          child: ListView(
            children: <Widget>[
              Icon(Icons.sports_esports_outlined, color: p.green, size: 28),
              const SizedBox(height: 20),
              for (final GameEntry e in gameEntries) ...<Widget>[
                Center(
                  child: _GameTile(entry: e, onTap: () => _open(context, e)),
                ),
                const SizedBox(height: 14),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _GameTile extends StatefulWidget {
  const _GameTile({required this.entry, required this.onTap});

  final GameEntry entry;
  final VoidCallback onTap;

  @override
  State<_GameTile> createState() => _GameTileState();
}

class _GameTileState extends State<_GameTile> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    return Tooltip(
      message: widget.entry.detail,
      child: Material(
        color: _down ? p.green : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: _down ? p.green : p.line, width: 1.4),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('game-${widget.entry.title}'),
          onTap: widget.onTap,
          onHighlightChanged: (bool v) => setState(() => _down = v),
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: SizedBox(
            width: 96,
            height: 96,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  widget.entry.icon,
                  color: _down ? p.onGreen : p.green,
                  size: 38,
                ),
                const SizedBox(height: 6),
                Text(
                  widget.entry.title,
                  style: TextStyle(
                    color: _down ? p.onGreen : p.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
