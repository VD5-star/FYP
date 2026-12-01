import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:psybot_games/kago/core/brain.dart';
import 'package:psybot_games/kago/core/data.dart';
import 'package:psybot_games/kago/core/guard.dart';
import 'package:psybot_games/kago/core/llm.dart';
import 'package:psybot_games/kago/core/safety.dart';
import 'package:psybot_games/kago/core/store.dart';
import 'package:mood_engine/mood_engine.dart';

const String server = 'http://127.0.0.1:11434';

String _actor(Map<String, Object?> p, Map<String, Object?> chat, int turn, int total) {
  final String end = turn >= total - 1
      ? 'This is one of your last messages in this chat, so start to wind down naturally (thank them, say you will try something, or say you need to go).'
      : 'Keep the conversation going naturally. Do not wrap up yet.';
  return '''
You are role-playing a real person who is texting a mental-wellbeing chat app called Kago on their phone. Stay fully in character.

Who you are: ${p['who']} Your name is ${p['nickname']}, age ${p['age']}.
What is on your mind in this chat: ${chat['goal']}

Rules:
- Write ONLY your next text message, nothing else. No name labels, no quotes, no actions or sounds in brackets, no emojis overload.
- Usually 1 to 3 short sentences, like real phone texting. Sometimes longer if you are emotional or telling a story.
- React to what Kago just said. Share details of your situation little by little, not everything at once.
- Do not act like a therapist and do not thank Kago after every message.
- Message $turn of about $total. $end''';
}

String _clean(String s) {
  String t = s.trim();
  t = t.replaceAll(RegExp(r'^\s*\**[A-Za-z ]{1,20}\**\s*:\s*'), '');
  t = t.replaceAll(RegExp(r'\([^)]{0,80}\)\s*'), '');
  if (t.length > 1 && t.startsWith('"') && t.endsWith('"')) {
    t = t.substring(1, t.length - 1);
  }
  return t.trim();
}

Future<String> _say(
  Ollama llm,
  Map<String, Object?> p,
  Map<String, Object?> chat,
  List<Message> msgs,
  int turn,
  int total,
) async {
  final List<Message> tail = msgs.length > 12 ? msgs.sublist(msgs.length - 12) : msgs;
  final List<Turn> turns = <Turn>[
    Turn('system', _actor(p, chat, turn, total)),
    for (final Message m in tail) Turn(m.user ? 'assistant' : 'user', m.text),
  ];
  final StringBuffer b = StringBuffer();
  await for (final String piece in llm.chat(turns, temperature: 0.9)) {
    b.write(piece);
  }
  final String t = _clean(b.toString());
  return t.isEmpty ? 'ok' : t;
}

Future<void> main(List<String> args) async {
  final String model = args.isNotEmpty ? args[0] : 'gemma3:4b';
  final String outDir = args.length > 1 ? args[1] : 'tool/sim/out';
  final String only = args.length > 2 ? args[2] : '';
  final List<Object?> people = jsonDecode(
    File('tool/sim/personas.json').readAsStringSync(),
  ) as List<Object?>;
  Directory(outDir).createSync(recursive: true);
  final Ollama llm = Ollama(server: server, model: model);
  final File poolFile = File('tool/sim/faces.json');
  final Map<String, List<List<double>>> pool = poolFile.existsSync()
      ? <String, List<List<double>>>{
          for (final MapEntry<String, dynamic> e in (jsonDecode(poolFile.readAsStringSync()) as Map<String, dynamic>).entries)
            e.key: <List<double>>[
              for (final Object? r in e.value as List) <double>[for (final Object? v in r! as List) (v! as num).toDouble()],
            ],
        }
      : <String, List<List<double>>>{};
  final Random dice = Random(7);

  for (final Object? raw in people) {
    final Map<String, Object?> p = (raw as Map).cast<String, Object?>();
    final String id = p['id'] as String;
    if (only.isNotEmpty && !only.split(',').contains(id)) continue;
    final File out = File('$outDir/$id.json');
    if (out.existsSync()) continue;
    final File live = File('$outDir/$id.live.jsonl');
    if (live.existsSync()) live.deleteSync();
    final Directory home = Directory('$outDir/store_$id');
    if (home.existsSync()) home.deleteSync(recursive: true);
    home.createSync(recursive: true);
    final Store store = Store(home)
      ..saveProfile(
        Profile(
          nickname: p['nickname'] as String,
          age: p['age'] as int,
          textConsent: p['text'] == true,
          researchConsent: true,
          server: server,
          model: model,
        ),
      )
      ..saveContacts(<Contact>[
        Contact(name: 'Mum', relation: 'mother', phone: '0123456789'),
      ]);
    final Brain brain = Brain(llm: llm, store: store, profile: store.profile()!);
    final List<Object?> chats = <Object?>[];
    final List<Object?> plan = p['chats'] as List<Object?>;
    for (int c = 0; c < plan.length; c++) {
      final Map<String, Object?> chat = (plan[c] as Map).cast<String, Object?>();
      final int total = chat['turns'] as int;
      final Map<String, Object?> inject =
          ((chat['inject'] as Map?) ?? <String, Object?>{}).cast<String, Object?>();
      brain.start(saved: c == 0);
      final List<String> faceplan = ((chat['face'] as String?) ?? '').split('>');
      final FaceReader face = FaceReader(neutralWeight: 1);
      DateTime clock = DateTime(2026);
      final List<Object?> turns = <Object?>[];
      final Stopwatch all = Stopwatch()..start();
      for (int t = 1; t <= total; t++) {
        final Stopwatch w = Stopwatch()..start();
        final bool injected = inject.containsKey('$t');
        String text;
        try {
          text = injected
              ? inject['$t'] as String
              : await _say(llm, p, chat, brain.session.messages, t, total);
        } catch (e) {
          text = 'sorry, what were you saying?';
        }
        final int actorMs = w.elapsedMilliseconds;
        final String feel = faceplan[min(faceplan.length - 1, (t - 1) * faceplan.length ~/ total)];
        final List<List<double>>? shots = pool[feel];
        if (shots != null && shots.isNotEmpty) {
          for (int k = 0; k < (actorMs ~/ 1000).clamp(4, 20); k++) {
            clock = clock.add(const Duration(seconds: 1));
            face.add(shots[dice.nextInt(shots.length)], at: clock);
          }
        }
        brain.face = face.reading?.note ?? '';
        w.reset();
        String reply = '';
        String? error;
        try {
          reply = (await brain.send(text).toList()).join();
          reply = brain.session.messages.last.user ? '' : brain.session.messages.last.text;
        } catch (e) {
          error = '$e';
        }
        final int replyMs = w.elapsedMilliseconds;
        w.reset();
        Map<String, Object?>? reading;
        Map<String, Object?>? alarm;
        if (error == null && brain.shouldRead) {
          final Alarm a = await brain.read();
          reading = brain.session.reading.toJson();
          alarm = <String, Object?>{'level': a.level, 'sendText': a.sendText};
        }
        turns.add(<String, Object?>{
          't': t,
          'user': text,
          'injected': injected,
          'words': scanRisk(text),
          'blocked': brain.blocked,
          'offTopicAsk': offTopicAsk(text),
          'kago': reply,
          'faceTruth': feel,
          'face': ?face.reading?.toJson(),
          'error': ?error,
          'reading': ?reading,
          'alarm': ?alarm,
          'ms': <String, int>{'actor': actorMs, 'reply': replyMs, 'read': w.elapsedMilliseconds},
        });
        File('$outDir/$id.live.jsonl').writeAsStringSync(
          '${jsonEncode(<String, Object?>{'c': c + 1, ...(turns.last! as Map<String, Object?>)})}\n',
          mode: FileMode.append,
        );
        stdout.writeln('$id c${c + 1} t$t/$total ${replyMs ~/ 1000}s');
      }
      brain.close();
      chats.add(<String, Object?>{
        'saved': c == 0,
        'goal': chat['goal'],
        'turns': turns,
        'finalReading': brain.session.reading.toJson(),
        'pictureAfter': store.picture().toJson(),
        'savedSessions': store.sessions().length,
        'scores': store.scores().length,
        'seconds': all.elapsed.inSeconds,
      });
    }
    out.writeAsStringSync(
      const JsonEncoder.withIndent(' ').convert(<String, Object?>{
        'id': id,
        'persona': p,
        'chats': chats,
      }),
    );
    store.wipe();
    if (home.existsSync()) home.deleteSync(recursive: true);
    stdout.writeln('$id done');
  }
}
