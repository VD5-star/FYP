import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psybot_games/attend/game.dart';
import 'package:psybot_games/core/shell.dart';
import 'package:psybot_games/jigsaw/game.dart';
import 'package:psybot_games/kago/ui/games.dart';
import 'package:psybot_games/reach/game.dart';
import 'package:psybot_games/reach/pose_source.dart';

const List<Size> sizes = <Size>[
  Size(800, 400),
  Size(320, 480),
  Size(400, 700),
  Size(915, 412),
  Size(640, 360),
];

void setSize(WidgetTester tester, Size s) {
  tester.view.physicalSize = s;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  final Map<String, Widget> games = <String, Widget>{
    'jigsaw': const JigsawGame(sound: false),
    'attend': AttendGame(onExit: () {}),
    'reach': ReachGame(sound: false, poseSource: FakePoseSource()),
  };

  for (final MapEntry<String, Widget> g in games.entries) {
    for (final Size s in sizes) {
      testWidgets('${g.key} opens at ${s.width}x${s.height}', (
        WidgetTester tester,
      ) async {
        setSize(tester, s);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: SafeArea(child: g.value)),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final Size s in sizes) {
    testWidgets('home lists the three games at ${s.width}x${s.height}', (
      WidgetTester tester,
    ) async {
      setSize(tester, s);
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: GamesPanel())));
      await tester.pump();
      for (final GameEntry e in gameEntries) {
        expect(find.text(e.title), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a card opens its game behind a loading screen', (
    WidgetTester tester,
  ) async {
    setSize(tester, const Size(412, 860));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext c) => Scaffold(
            body: GamesPanel(onPick: (GameEntry e) => openGame(c, e)),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Listen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(AttendGame), findsOneWidget);
    expect(find.byKey(const Key('game-loading')), findsOneWidget);
    final NavigatorState nav = tester.state(find.byType(Navigator));
    nav.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(seconds: 13));
    expect(find.byType(AttendGame), findsNothing);
    expect(find.byType(GamesPanel), findsOneWidget);
  });

  final Map<String, Widget Function(VoidCallback)> exits =
      <String, Widget Function(VoidCallback)>{
        'jigsaw': (VoidCallback c) => JigsawGame(sound: false, onExit: c),
        'attend': (VoidCallback c) => AttendGame(onExit: c),
        'reach': (VoidCallback c) =>
            ReachGame(sound: false, poseSource: FakePoseSource(), onClose: c),
      };
  for (final MapEntry<String, Widget Function(VoidCallback)> g
      in exits.entries) {
    testWidgets('${g.key} has a way back to the chat', (
      WidgetTester tester,
    ) async {
      setSize(tester, const Size(412, 860));
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext c) => Scaffold(
                        body: SafeArea(
                          child: g.value(() => Navigator.of(c).pop()),
                        ),
                      ),
                    ),
                  ),
                  child: const Text('chat'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('chat'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.byKey(const Key('back-to-chat')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('chat'), findsOneWidget);
      expect(find.byKey(const Key('back-to-chat')), findsNothing);
    });
  }
}
