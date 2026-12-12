import 'dart:convert';
import 'dart:math';

import 'data.dart';
import 'guard.dart';
import 'llm.dart';
import 'local.dart';
import 'prompts.dart' as prompts;
import 'safety.dart';
import 'store.dart';

const int historyWindow = 16;
const int keepItems = 6;
const int firstRead = 3;
const int readEvery = 2;

class Brain {
  Brain({required this.llm, required this.store, required this.profile})
    : picture = store.picture(),
      session = Session();

  Llm llm;
  final Store store;
  Profile profile;
  Reading picture;
  Session session;
  int _words = 0;
  int _peak = 0;
  String _scope = '';
  String face = '';
  final List<Play> _plays = <Play>[];
  Message? _back;
  int? _daysAway;
  int _foldedAt = 0;
  bool _blocked = false;

  List<Contact> get contacts => store.contacts();

  void start({bool saved = true}) {
    close();
    session = Session(saved: saved);
    session.messages.add(Message(false, greeting()));
    _words = 0;
    _peak = 0;
    _scope = '';
    _plays.clear();
    _foldedAt = 0;
    _daysAway = null;
  }

  void resume(Session s) {
    close();
    session = s;
    _plays.clear();
    _words = 0;
    _peak = 0;
    for (final Message m in s.messages) {
      if (m.user) _peak = max(_peak, scanRisk(m.text));
    }
    _foldedAt = s.messages.length;
    final DateTime? last = s.last;
    _daysAway = last == null ? null : DateTime.now().difference(last).inDays;
  }

  String greeting() {
    final String n = profile.callName;
    final List<String> lines = <String>[
      "Hi $n, I'm Kago. This is your space to talk about whatever is on your mind, big or small. How are you doing today?",
      "Hey $n, good to see you. I'm here to listen. What's been on your mind lately?",
      "Hello $n. Take your time, there's no rush here. How has your day been?",
    ];
    return lines[Random().nextInt(lines.length)];
  }

  void keep(bool saved) {
    if (session.saved == saved) return;
    session.saved = saved;
    if (saved) {
      store.saveSession(session);
    } else {
      store.deleteSession(session.id);
    }
  }

  Alarm earlyFor(String text) =>
      judge(words: scanRisk(text.trim()), model: 0, consent: profile.textConsent);

  List<Turn> _turns() {
    final List<Turn> out = <Turn>[
      Turn(
        'system',
        prompts.system(
          profile: profile,
          picture: picture,
          now: session.reading,
          risk: max(_words, session.reading.risk),
          scope: _scope,
          face: face,
          daysAway: _daysAway,
          games: <String>[for (final Play p in _plays) p.summary].join('; '),
        ),
      ),
    ];
    final List<Message> all = session.messages;
    final List<Message> tail = all.length > historyWindow
        ? all.sublist(all.length - historyWindow)
        : all;
    for (final Message m in tail) {
      out.add(Turn(m.user ? 'user' : 'assistant', m.text));
    }
    return out;
  }

  bool get blocked => _blocked;

  static final RegExp _offer = RegExp(
    r'\bthe (listen|puzzle|move) game\b',
    caseSensitive: false,
  );

  String? get suggested {
    if (max(_words, session.reading.risk) >= 2) return null;
    final List<Message> m = session.messages;
    if (m.isEmpty || m.last.user || identical(m.last, _back)) return null;
    final RegExpMatch? hit = _offer.firstMatch(m.last.text);
    if (hit == null) return null;
    final String g = hit.group(1)!.toLowerCase();
    return g[0].toUpperCase() + g.substring(1);
  }

  String? played(Play p) {
    store.addPlay(p);
    if (p.seconds < 5) return null;
    _plays.add(p);
    final String line = p.finished
        ? 'Welcome back! You finished the ${p.game} game. How was that for you?'
        : 'Welcome back. You gave the ${p.game} game a try. How did it feel?';
    _back = Message(false, line);
    session.messages.add(_back!);
    store.saveSession(session);
    return line;
  }

  String _shape(String t) =>
      max(_words, session.reading.risk) >= 2 ? crisisOnly(t) : t;

  int get words => _words;

  bool get shouldRead {
    if (_blocked) return false;
    if (_words > 0) return true;
    final int n = session.messages.where((Message m) => m.user).length;
    return n >= firstRead && (n - firstRead) % readEvery == 0;
  }

  String _recent() => session.messages
      .where((Message m) => m.user)
      .toList()
      .reversed
      .take(4)
      .map((Message m) => m.text)
      .join(' ');

  Stream<String> send(String text) async* {
    final String clean = text.trim();
    if (clean.isEmpty) return;
    session.messages.add(Message(true, clean));
    _words = scanRisk(clean);
    _peak = max(_peak, _words);
    final String scope = scanScope(clean);
    if (scope.isNotEmpty) _scope = scope;
    _blocked = _words == 0 && offTopicAsk(clean);
    if (_blocked) {
      final Message r = Message(false, redirect());
      session.messages.add(r);
      _daysAway = null;
      store.saveSession(session);
      yield r.text;
      return;
    }
    final String? quick = _words == 0 ? quickReply(clean, profile.callName) : null;
    if (quick != null) {
      _blocked = true;
      session.messages.add(Message(false, quick));
      _daysAway = null;
      store.saveSession(session);
      yield quick;
      return;
    }
    final Message reply = Message(false, '');
    final List<Turn> turns = _turns();
    final Session chat = session;
    chat.messages.add(reply);
    String raw = '';
    bool cut = false;
    try {
      await for (final String piece in llm.chat(turns)) {
        raw += piece;
        if (looksLikeCode(raw)) {
          reply.text = redirect();
          cut = true;
          yield '';
          break;
        }
        reply.text = _shape(tidy(raw));
        yield piece;
      }
      if (!cut && _words == 0 && wantsIdea(clean) && !gaveIdea(raw)) {
        final String more = ' ${ideaFor('${_recent()} $clean')}';
        raw += more;
        reply.text = _shape(tidy(raw));
        yield more;
      }
    } finally {
      if (!cut) reply.text = _shape(tidy(raw, done: true));
      reply.text = reply.text.trim();
      if (reply.text.isEmpty) chat.messages.remove(reply);
      _daysAway = null;
      store.saveSession(chat);
    }
  }

  Future<Alarm> read() async {
    Reading r;
    try {
      final String raw = await llm.json(
        llm is OnDevice
            ? <Turn>[
                ..._turns(),
                const Turn(
                  'user',
                  'Pause the chat. ${prompts.analyst}\n'
                      'The PERSON is the user in the conversation above. '
                      'Reply with the JSON reading only.',
                ),
              ]
            : <Turn>[
                const Turn('system', prompts.analyst),
                Turn('user', prompts.transcript(session.messages)),
              ],
      );
      final Object? j = jsonDecode(raw);
      r = j is Map ? Reading.fromJson(j.cast<String, Object?>()) : Reading();
    } catch (_) {
      r = Reading(risk: session.reading.risk);
    }
    final int model = _peak >= 2 ? r.risk : min(r.risk, 1);
    session.reading = merge(session.reading, r)..risk = model;
    store.saveSession(session);
    return judge(
      words: _words,
      model: model,
      consent: profile.textConsent,
    );
  }

  void close() {
    final bool talked = session.messages.any((Message m) => m.user);
    if (!talked || session.messages.length == _foldedAt) return;
    _foldedAt = session.messages.length;
    if (session.saved) {
      picture = fold(picture, session.reading);
      store.savePicture(picture);
      store.saveSession(session);
      if (profile.researchConsent && session.reading.levels.isNotEmpty) {
        store.addScore(Score(levels: Map<String, double>.of(session.reading.levels)));
      }
    }
  }

  void forget() {
    store.forget();
    picture = Reading();
    session.reading = Reading();
  }
}

List<String> _join(List<String> old, List<String> add) {
  final List<String> out = <String>[
    for (final String s in old)
      if (!add.any((String a) => a.toLowerCase() == s.toLowerCase())) s,
    ...add,
  ];
  return out.length > keepItems ? out.sublist(out.length - keepItems) : out;
}

Reading merge(Reading old, Reading add) => Reading(
  levels: add.levels.isEmpty ? old.levels : add.levels,
  flags: add.flags.isEmpty ? old.flags : add.flags,
  risk: add.risk,
  personProblem: add.personProblem,
  personRole: add.personRole,
  offTopic: add.offTopic,
  outOfScope: add.outOfScope || old.outOfScope,
  likes: _join(old.likes, add.likes),
  hurts: _join(old.hurts, add.hurts),
  helps: _join(old.helps, add.helps),
  triggers: _join(old.triggers, add.triggers),
  note: add.note.isNotEmpty ? add.note : old.note,
);

Reading fold(Reading stored, Reading s) {
  final Map<String, double> levels = <String, double>{};
  for (final String k in <String>{...stored.levels.keys, ...s.levels.keys}) {
    final double? a = stored.levels[k];
    final double? b = s.levels[k];
    levels[k] = a == null
        ? b!
        : b == null
        ? a
        : double.parse((a * 0.6 + b * 0.4).toStringAsFixed(2));
  }
  return Reading(
    levels: levels,
    flags: _join(stored.flags.toList(), s.flags.toList()).toSet(),
    likes: _join(stored.likes, s.likes),
    hurts: _join(stored.hurts, s.hurts),
    helps: _join(stored.helps, s.helps),
    triggers: _join(stored.triggers, s.triggers),
    note: s.note.isNotEmpty ? s.note : stored.note,
  );
}
