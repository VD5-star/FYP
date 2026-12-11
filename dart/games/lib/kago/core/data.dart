import 'dart:math';

enum Situation { low, anxious, danger, anytime }

const Map<Situation, String> situationNames = <Situation, String>{
  Situation.low: 'feeling low',
  Situation.anxious: 'anxious or stressed',
  Situation.danger: 'in danger',
  Situation.anytime: 'anytime',
};

String newId() {
  final Random r = Random.secure();
  return List<String>.generate(
    16,
    (_) => r.nextInt(16).toRadixString(16),
  ).join();
}

class Profile {
  Profile({
    required this.nickname,
    this.name = '',
    required this.age,
    this.textConsent = false,
    this.researchConsent = false,
    this.dark = true,
    this.camera = true,
    this.crashReports = true,
    this.lock = false,
    this.fingerprint = false,
    this.remindAt = -1,
    this.email = '',
    this.cheer = false,
    this.cheerAm = 8 * 60,
    this.cheerPm = 21 * 60,
    List<Ping>? pings,
  }) : pings = pings ?? <Ping>[];

  static const String defaultModel = String.fromEnvironment(
    'KAGO_MODEL',
    defaultValue: 'gemma3:1b',
  );

  String nickname;
  String name;
  int age;
  bool textConsent;
  bool researchConsent;
  bool dark;
  bool camera;
  bool crashReports;
  bool lock;
  bool fingerprint;
  int remindAt;
  String email;
  bool cheer;
  int cheerAm;
  int cheerPm;
  List<Ping> pings;

  String get callName => nickname.isNotEmpty ? nickname : name;

  String get ageBand {
    if (age < 25) return 'young adult (18-24)';
    if (age < 40) return 'adult (25-39)';
    return 'mature adult (40+)';
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'nickname': nickname,
    'name': name,
    'age': age,
    'textConsent': textConsent,
    'researchConsent': researchConsent,
    'dark': dark,
    'camera': camera,
    'crashReports': crashReports,
    'lock': lock,
    'fingerprint': fingerprint,
    'remindAt': remindAt,
    'email': email,
    'cheer': cheer,
    'cheerAm': cheerAm,
    'cheerPm': cheerPm,
    'pings': <Object?>[for (final Ping x in pings) x.toJson()],
  };

  static Profile fromJson(Map<String, Object?> j) {
    final Profile p = _read(j);
    if (p.remindAt >= 0) {
      if (p.pings.isEmpty) p.pings.add(Ping(everyDays: 1, times: <int>[p.remindAt]));
      p.remindAt = -1;
    }
    return p;
  }

  static Profile _read(Map<String, Object?> j) => Profile(
    nickname: j['nickname'] as String? ?? '',
    name: j['name'] as String? ?? '',
    age: (j['age'] as num?)?.toInt() ?? 18,
    textConsent: j['textConsent'] as bool? ?? false,
    researchConsent: j['researchConsent'] as bool? ?? false,
    dark: j['dark'] as bool? ?? true,
    camera: j['camera'] as bool? ?? true,
    crashReports: j['crashReports'] as bool? ?? true,
    lock: j['lock'] as bool? ?? false,
    fingerprint: j['fingerprint'] as bool? ?? false,
    remindAt: (j['remindAt'] as num?)?.toInt() ?? -1,
    email: j['email'] as String? ?? '',
    cheer: j['cheer'] as bool? ?? false,
    cheerAm: (j['cheerAm'] as num?)?.toInt() ?? 8 * 60,
    cheerPm: (j['cheerPm'] as num?)?.toInt() ?? 21 * 60,
    pings: <Ping>[
      for (final Object? x in j['pings'] as List<Object?>? ?? <Object?>[])
        if (x is Map) Ping.fromJson(x.cast<String, Object?>()),
    ],
  );
}

class Ping {
  Ping({
    String? id,
    this.everyDays = 0,
    Set<int>? weekdays,
    required this.times,
    this.reach = false,
    DateTime? from,
  }) : id = id ?? DateTime.now().microsecondsSinceEpoch.toString(),
       weekdays = weekdays ?? <int>{},
       from = from ?? DateTime.now();

  final String id;
  int everyDays;
  Set<int> weekdays;
  List<int> times;
  bool reach;
  DateTime from;

  static const List<String> dayNames = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  bool get valid =>
      times.isNotEmpty && (everyDays > 0 || weekdays.isNotEmpty);

  String get when {
    final List<int> t = List<int>.of(times)..sort();
    final String at = t.map(clock).join(', ');
    if (everyDays == 1) return 'Every day at $at';
    if (everyDays > 1) return 'Every $everyDays days at $at';
    final List<int> d = weekdays.toList()..sort();
    return 'Every ${d.map((int x) => dayNames[x - 1]).join(', ')} at $at';
  }

  String get what => reach ? 'Reach out to someone' : 'Talk to Kago';

  List<DateTime> between(DateTime start, DateTime end) {
    final List<DateTime> out = <DateTime>[];
    final DateTime base = DateTime(from.year, from.month, from.day);
    for (
      DateTime day = DateTime(start.year, start.month, start.day);
      !day.isAfter(end);
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      final bool on = everyDays > 0
          ? !day.isBefore(base) &&
                DateTime.utc(day.year, day.month, day.day)
                            .difference(
                              DateTime.utc(base.year, base.month, base.day),
                            )
                            .inDays %
                        everyDays ==
                    0
          : weekdays.contains(day.weekday);
      if (!on) continue;
      for (final int m in times) {
        final DateTime at = DateTime(
          day.year,
          day.month,
          day.day,
          m ~/ 60,
          m % 60,
        );
        if (at.isAfter(start) && !at.isAfter(end)) out.add(at);
      }
    }
    out.sort();
    return out;
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'everyDays': everyDays,
    'weekdays': weekdays.toList()..sort(),
    'times': times,
    'reach': reach,
    'from': from.toIso8601String(),
  };

  static Ping fromJson(Map<String, Object?> j) => Ping(
    id: j['id'] as String?,
    everyDays: (j['everyDays'] as num?)?.toInt() ?? 0,
    weekdays: <int>{
      for (final Object? x in j['weekdays'] as List<Object?>? ?? <Object?>[])
        if (x is num) x.toInt(),
    },
    times: <int>[
      for (final Object? x in j['times'] as List<Object?>? ?? <Object?>[])
        if (x is num) x.toInt(),
    ],
    reach: j['reach'] as bool? ?? false,
    from: DateTime.tryParse(j['from'] as String? ?? ''),
  );
}

String clock(int minutes) {
  final int h = minutes ~/ 60;
  final int m = minutes % 60;
  final String ap = h < 12 ? 'AM' : 'PM';
  final int h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:${m.toString().padLeft(2, '0')} $ap';
}

class Contact {
  Contact({
    required this.name,
    this.relation = '',
    required this.phone,
    Set<Situation>? situations,
  }) : situations = situations ?? <Situation>{Situation.anytime};

  String name;
  String relation;
  String phone;
  Set<Situation> situations;

  bool fits(Situation s) =>
      situations.contains(s) || situations.contains(Situation.anytime);

  Map<String, Object?> toJson() => <String, Object?>{
    'name': name,
    'relation': relation,
    'phone': phone,
    'situations': <String>[for (final Situation s in situations) s.name],
  };

  static Contact fromJson(Map<String, Object?> j) => Contact(
    name: j['name'] as String? ?? '',
    relation: j['relation'] as String? ?? '',
    phone: j['phone'] as String? ?? '',
    situations: <Situation>{
      for (final Object? s
          in (j['situations'] as List<Object?>? ?? <Object?>[]))
        ...Situation.values.where((Situation v) => v.name == s),
    },
  );
}

class Hotline {
  const Hotline(this.name, this.number, this.detail);

  final String name;
  final String number;
  final String detail;
}

const List<Hotline> hotlines = <Hotline>[
  Hotline('Emergency', '999', 'police, ambulance, fire'),
  Hotline('Befrienders KL', '0376272929', '24 hours, emotional support'),
  Hotline('Talian HEAL', '15555', 'mental health support line'),
  Hotline('Talian Kasih', '15999', '24 hours, welfare and crisis'),
];

class Message {
  Message(this.user, this.text, {DateTime? at}) : at = at ?? DateTime.now();

  final bool user;
  String text;
  final DateTime at;

  Map<String, Object?> toJson() => <String, Object?>{
    'user': user,
    'text': text,
    'at': at.toIso8601String(),
  };

  static Message fromJson(Map<String, Object?> j) => Message(
    j['user'] as bool? ?? false,
    j['text'] as String? ?? '',
    at: DateTime.tryParse(j['at'] as String? ?? ''),
  );
}

class Session {
  Session({
    String? id,
    this.saved = true,
    List<Message>? messages,
    Reading? reading,
  }) : id = id ?? newId(),
       messages = messages ?? <Message>[],
       reading = reading ?? Reading();

  final String id;
  bool saved;
  final List<Message> messages;
  Reading reading;

  DateTime? get last => messages.isEmpty ? null : messages.last.at;

  String get title {
    for (final Message m in messages) {
      if (m.user) {
        final String t = m.text.trim().replaceAll(RegExp(r'\s+'), ' ');
        return t.length > 40 ? '${t.substring(0, 40)}...' : t;
      }
    }
    return 'New chat';
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'saved': saved,
    'messages': <Object?>[for (final Message m in messages) m.toJson()],
    'reading': reading.toJson(),
  };

  static Session fromJson(Map<String, Object?> j) => Session(
    id: j['id'] as String?,
    saved: j['saved'] as bool? ?? true,
    messages: <Message>[
      for (final Object? m in (j['messages'] as List<Object?>? ?? <Object?>[]))
        Message.fromJson((m as Map<Object?, Object?>).cast<String, Object?>()),
    ],
    reading: Reading.fromJson(
      (j['reading'] as Map<Object?, Object?>? ?? <Object?, Object?>{})
          .cast<String, Object?>(),
    ),
  );
}

const List<String> levelNames = <String>['anxiety', 'sadness', 'stress'];

const List<String> flagNames = <String>[
  'loneliness',
  'let_down',
  'despair',
  'distraction',
  'low_confidence',
  'hopelessness',
  'poor_sleep',
  'study_pressure',
  'work_pressure',
  'family_pressure',
  'relationship_pressure',
];

class Reading {
  Reading({
    Map<String, double>? levels,
    Set<String>? flags,
    this.risk = 0,
    this.personProblem = false,
    this.personRole = '',
    this.offTopic = false,
    this.outOfScope = false,
    List<String>? likes,
    List<String>? hurts,
    List<String>? helps,
    List<String>? triggers,
    this.note = '',
  }) : levels = levels ?? <String, double>{},
       flags = flags ?? <String>{},
       likes = likes ?? <String>[],
       hurts = hurts ?? <String>[],
       helps = helps ?? <String>[],
       triggers = triggers ?? <String>[];

  final Map<String, double> levels;
  final Set<String> flags;
  int risk;
  bool personProblem;
  String personRole;
  bool offTopic;
  bool outOfScope;
  final List<String> likes;
  final List<String> hurts;
  final List<String> helps;
  final List<String> triggers;
  String note;

  bool get empty =>
      levels.isEmpty &&
      flags.isEmpty &&
      likes.isEmpty &&
      hurts.isEmpty &&
      helps.isEmpty &&
      triggers.isEmpty &&
      note.isEmpty;

  Map<String, Object?> toJson() => <String, Object?>{
    'levels': levels,
    'flags': flags.toList(),
    'risk': risk,
    'personProblem': personProblem,
    'personRole': personRole,
    'offTopic': offTopic,
    'outOfScope': outOfScope,
    'likes': likes,
    'hurts': hurts,
    'helps': helps,
    'triggers': triggers,
    'note': note,
  };

  static List<String> _words(Object? v) => <String>[
    for (final Object? x in (v is List ? v : const <Object?>[]))
      if (x is String && x.trim().isNotEmpty) x.trim(),
  ];

  static String _role(Map<String, Object?> j) {
    final String r = (j['personRole'] as String? ?? '').trim();
    return const <String>{
          'none',
          'n/a',
          'na',
          'null',
          'unknown',
          'self',
        }.contains(r.toLowerCase())
        ? ''
        : r;
  }

  static Reading fromJson(Map<String, Object?> j) {
    final Map<String, double> levels = <String, double>{};
    final Object? lv = j['levels'];
    if (lv is Map) {
      for (final MapEntry<Object?, Object?> e in lv.entries) {
        if (e.value is num) {
          levels['${e.key}'] = (e.value! as num).toDouble().clamp(0, 10);
        }
      }
    }
    return Reading(
      levels: levels,
      flags: _words(j['flags']).where(flagNames.contains).toSet(),
      risk: ((j['risk'] as num?)?.toInt() ?? 0).clamp(0, 3),
      personProblem:
          (j['personProblem'] as bool? ?? false) || _role(j).isNotEmpty,
      personRole: _role(j),
      offTopic: j['offTopic'] as bool? ?? false,
      outOfScope: j['outOfScope'] as bool? ?? false,
      likes: _words(j['likes']),
      hurts: _words(j['hurts']),
      helps: _words(j['helps']),
      triggers: _words(j['triggers']),
      note: j['note'] as String? ?? '',
    );
  }
}

class Score {
  Score({String? id, DateTime? day, required this.levels})
    : id = id ?? newId(),
      day = day ?? DateTime.now();

  final String id;
  final DateTime day;
  final Map<String, double> levels;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'day': day.toIso8601String().substring(0, 10),
    'levels': levels,
  };

  static Score fromJson(Map<String, Object?> j) => Score(
    id: j['id'] as String?,
    day: DateTime.tryParse(j['day'] as String? ?? ''),
    levels: <String, double>{
      for (final MapEntry<Object?, Object?> e
          in (j['levels'] as Map<Object?, Object?>? ?? <Object?, Object?>{})
              .entries)
        if (e.value is num) '${e.key}': (e.value! as num).toDouble(),
    },
  );
}

class Play {
  Play({
    required this.game,
    DateTime? at,
    required this.seconds,
    required this.finished,
    this.detail = '',
  }) : at = at ?? DateTime.now();

  final String game;
  final DateTime at;
  final int seconds;
  final bool finished;
  final String detail;

  String get length {
    if (seconds < 60) return 'under a minute';
    final int m = (seconds / 60).round();
    return m == 1 ? 'about a minute' : 'about $m minutes';
  }

  String get summary =>
      'the $game game for $length, ${finished ? 'finished it' : 'left before the end'}'
      '${detail.isEmpty ? '' : ' ($detail)'}';

  Map<String, Object?> toJson() => <String, Object?>{
    'game': game,
    'at': at.toIso8601String(),
    'seconds': seconds,
    'finished': finished,
    'detail': detail,
  };

  static Play fromJson(Map<String, Object?> j) => Play(
    game: j['game'] as String? ?? '',
    at: DateTime.tryParse(j['at'] as String? ?? ''),
    seconds: (j['seconds'] as num?)?.toInt() ?? 0,
    finished: j['finished'] as bool? ?? false,
    detail: j['detail'] as String? ?? '',
  );
}
