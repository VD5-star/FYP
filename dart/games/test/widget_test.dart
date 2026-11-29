import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psybot_games/attend/game.dart';
import 'package:psybot_games/core/shell.dart';
import 'package:psybot_games/jigsaw/game.dart';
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
      await tester.pumpWidget(const PsyBotApp());
      await tester.pump();
      for (final GameEntry e in gameEntries) {
        expect(find.text(e.title), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a card opens its game and back returns home', (
    WidgetTester tester,
  ) async {
    setSize(tester, const Size(412, 860));
    await tester.pumpWidget(const PsyBotApp());
    await tester.pump();
    await tester.tap(find.text('attend'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(AttendGame), findsOneWidget);
    final NavigatorState nav = tester.state(find.byType(Navigator));
    nav.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(AttendGame), findsNothing);
    expect(find.text('pick a game'), findsOneWidget);
  });
}
