import 'package:flutter/material.dart';

import '../attend/draw.dart';
import '../attend/game.dart';
import '../jigsaw/draw.dart';
import '../jigsaw/game.dart';
import '../reach/draw.dart';
import '../reach/game.dart';
import 'ui.dart';

const Color shellBackground = Color(0xFF0F1418);

const Look homeLook = Look(
  top: Color(0xFF1B252C),
  bottom: Color(0xFF0B1013),
  accent: Color(0xFFE8EEF2),
  onAccent: Color(0xFF101418),
);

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
    'attend',
    'five sounds, one at a time',
    Icons.headphones_rounded,
    attendLook,
    (VoidCallback close) => AttendGame(onExit: close),
  ),
  GameEntry(
    'jigsaw',
    'put a picture back together',
    Icons.extension_rounded,
    jigsawLook,
    (VoidCallback close) => const JigsawGame(),
  ),
  GameEntry(
    'reach',
    'move your body to meet the targets',
    Icons.accessibility_new_rounded,
    reachLook,
    (VoidCallback close) => ReachGame(onClose: close),
  ),
];

class PsyBotApp extends StatelessWidget {
  const PsyBotApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PsyBot',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: shellBackground,
      ),
      home: const Scaffold(backgroundColor: shellBackground, body: Home()),
    );
  }
}

class GamePage extends StatelessWidget {
  const GamePage({super.key, required this.entry});

  final GameEntry entry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: entry.look.bottom,
      body: SafeArea(
        child: entry.build(() => Navigator.of(context).maybePop()),
      ),
    );
  }
}

class Home extends StatelessWidget {
  const Home({super.key});

  void _open(BuildContext context, GameEntry e) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (BuildContext _) => GamePage(entry: e)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Backdrop(
      look: homeLook,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints c) {
            final bool wide = c.maxWidth > c.maxHeight;
            final Widget title = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'PsyBot',
                  style: TextStyle(
                    color: homeLook.text,
                    fontSize: 36,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'pick a game',
                  style: TextStyle(color: homeLook.faint, fontSize: 16),
                ),
              ],
            );
            final List<Widget> cards = <Widget>[
              for (final GameEntry e in gameEntries)
                GameCard(entry: e, onTap: () => _open(context, e)),
            ];
            if (wide) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    title,
                    const SizedBox(height: 20),
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          for (int i = 0; i < cards.length; i++) ...<Widget>[
                            if (i > 0) const SizedBox(width: 16),
                            Expanded(child: cards[i]),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
              children: <Widget>[
                title,
                const SizedBox(height: 28),
                for (int i = 0; i < cards.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 16),
                  SizedBox(height: 112, child: cards[i]),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class GameCard extends StatelessWidget {
  const GameCard({super.key, required this.entry, required this.onTap});

  final GameEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Look l = entry.look;
    return Material(
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[l.top, l.bottom],
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints c) {
                final Widget badge = Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: l.accent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(entry.icon, color: l.onAccent, size: 30),
                );
                final Widget words = Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      entry.title,
                      style: TextStyle(
                        color: l.text,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: l.dim, fontSize: 15),
                    ),
                  ],
                );
                if (c.maxHeight < 170) {
                  return Row(
                    children: <Widget>[
                      badge,
                      const SizedBox(width: 16),
                      Expanded(child: words),
                      Icon(Icons.chevron_right_rounded, color: l.faint),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[badge, const Spacer(), words],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
