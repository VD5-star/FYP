import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/shell.dart';
import 'face.dart';
import 'music.dart';
import 'motion.dart';
import 'palette.dart';

Future<GameRun> openGame(BuildContext context, GameEntry e) async {
  final NavigatorState nav = Navigator.of(context);
  await Player.instance.release();
  await FaceWatch.instance.stop();
  final GameRun run = GameRun(e.title);
  await nav.push(
    MaterialPageRoute<void>(
      builder: (_) => GamePage(entry: e, run: run),
    ),
  );
  await FaceWatch.instance.start();
  return run;
}

class CardStyle {
  const CardStyle(this.from, this.to, this.ink, this.about);

  final Color from;
  final Color to;
  final Color ink;
  final String about;
}

const Map<String, CardStyle> cardStyles = <String, CardStyle>{
  'Listen': CardStyle(
    Color(0xFF2E6F95),
    Color(0xFF7FC8D9),
    Color(0xFFF4FBFD),
    'Five calm sounds, one at a time. Good for a busy or worried mind.',
  ),
  'Puzzle': CardStyle(
    Color(0xFFC9772B),
    Color(0xFFF3C97A),
    Color(0xFFFFFAF1),
    'Put a picture back together at your own pace. Good for overthinking.',
  ),
  'Move': CardStyle(
    Color(0xFFC2505A),
    Color(0xFFF2A0A4),
    Color(0xFFFFF6F6),
    'Light movement in front of the camera. Good for low energy or a tense body.',
  ),
};

Future<void> showGamesPanel(
  BuildContext context,
  ValueChanged<GameRun> onPlayed,
) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close games',
    barrierColor: const Color(0x99000000),
    transitionDuration: const Duration(milliseconds: 420),
    pageBuilder: (BuildContext c, Animation<double> a, Animation<double> b) =>
        Align(
          alignment: Alignment.topCenter,
          child: GamesPanel(
            onPick: (GameEntry e) async {
              Navigator.of(c).pop();
              final GameRun run = await openGame(context, e);
              onPlayed(run);
            },
          ),
        ),
    transitionBuilder:
        (
          BuildContext c,
          Animation<double> a,
          Animation<double> b,
          Widget child,
        ) {
          final Animation<double> curve = CurvedAnimation(
            parent: a,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, -1),
              end: Offset.zero,
            ).animate(curve),
            child: child,
          );
        },
  );
}

class GamesPanel extends StatelessWidget {
  const GamesPanel({super.key, this.onPick});

  final Future<void> Function(GameEntry e)? onPick;

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    return Material(
      color: p.base,
      elevation: 12,
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: SafeArea(
        bottom: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.sports_esports_outlined,
                      color: p.green,
                      size: 26,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Games',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                for (final GameEntry e in gameEntries) ...<Widget>[
                  Rise(
                    delay: 120 + 90 * gameEntries.indexOf(e),
                    from: -18,
                    child: GameCard(entry: e, onTap: () => onPick?.call(e)),
                  ),
                  const SizedBox(height: 12),
                ],
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: p.line,
                      borderRadius: BorderRadius.circular(3),
                    ),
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

class GameCard extends StatelessWidget {
  const GameCard({super.key, required this.entry, required this.onTap});

  final GameEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final CardStyle s =
        cardStyles[entry.title] ??
        const CardStyle(Color(0xFF356B51), Color(0xFF74C69D), Colors.white, '');
    return Material(
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[s.from, s.to],
          ),
        ),
        child: InkWell(
          key: Key('game-${entry.title}'),
          onTap: onTap,
          child: SizedBox(
            height: 128,
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 120,
                  child: CustomPaint(
                    painter: ThumbPainter(entry.title, s.ink),
                    child: const SizedBox.expand(),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 14, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(
                          entry.title,
                          style: TextStyle(
                            color: s.ink,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          s.about.isEmpty ? entry.detail : s.about,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: s.ink.withValues(alpha: 0.92),
                            fontSize: 14.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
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

class ThumbPainter extends CustomPainter {
  const ThumbPainter(this.game, this.ink);

  final String game;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height / 2);
    final Paint line = Paint()
      ..color = ink.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final Paint fill = Paint()..color = ink.withValues(alpha: 0.9);
    switch (game) {
      case 'Listen':
        canvas.drawCircle(c, 9, fill);
        for (int i = 1; i <= 3; i++) {
          final Paint ring = Paint()
            ..color = ink.withValues(alpha: 0.85 - i * 0.2)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4;
          canvas.drawArc(
            Rect.fromCircle(center: c, radius: 14.0 + i * 13),
            -math.pi / 3,
            math.pi * 2 / 3,
            false,
            ring,
          );
          canvas.drawArc(
            Rect.fromCircle(center: c, radius: 14.0 + i * 13),
            math.pi * 2 / 3,
            math.pi * 2 / 3,
            false,
            ring,
          );
        }
      case 'Puzzle':
        const double k = 26;
        final Offset o = c - const Offset(k, k);
        for (int i = 0; i < 2; i++) {
          for (int j = 0; j < 2; j++) {
            final bool lifted = i == 1 && j == 0;
            final Offset at =
                o +
                Offset(i * k, j * k) +
                (lifted ? const Offset(10, -10) : Offset.zero);
            final RRect r = RRect.fromRectAndRadius(
              Rect.fromLTWH(at.dx + 2, at.dy + 2, k - 4, k - 4),
              const Radius.circular(5),
            );
            canvas.drawRRect(
              r,
              lifted ? fill : (Paint()..color = ink.withValues(alpha: 0.45)),
            );
          }
        }
        canvas.drawCircle(o + const Offset(k, k / 2), 6, fill);
      default:
        canvas.drawCircle(c + const Offset(0, -26), 8, fill);
        canvas.drawLine(
          c + const Offset(0, -16),
          c + const Offset(0, 12),
          line,
        );
        canvas.drawLine(
          c + const Offset(0, -8),
          c + const Offset(-22, -24),
          line,
        );
        canvas.drawLine(
          c + const Offset(0, -8),
          c + const Offset(22, -20),
          line,
        );
        canvas.drawLine(
          c + const Offset(0, 12),
          c + const Offset(-14, 34),
          line,
        );
        canvas.drawLine(
          c + const Offset(0, 12),
          c + const Offset(14, 34),
          line,
        );
        final Paint target = Paint()
          ..color = ink.withValues(alpha: 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3;
        canvas.drawCircle(c + const Offset(-34, -34), 9, target);
        canvas.drawCircle(c + const Offset(34, -30), 9, target);
    }
  }

  @override
  bool shouldRepaint(ThumbPainter old) => old.game != game || old.ink != ink;
}
