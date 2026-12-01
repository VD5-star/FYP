import 'data.dart';

const List<String> _harm = <String>[
  r'kill(ing)? my ?self',
  r'end(ing)? (my|it) (life|all)',
  r'end it all',
  r'take my (own )?life',
  r'suicid',
  r'hurt(ing)? my ?self',
  r'harm(ing)? my ?self',
  r'self[- ]?harm',
  r'cut(ting)? my ?self',
  r"(don'?t|do not) want to (live|be alive|exist)",
  r'want(ed)? to die',
  r'wish i (was|were) dead',
  r'better off (dead|without me)',
  r'no reason to live',
  r'not (be|being) here anymore',
  r'disappear forever',
  r'take (them all|all of them|all (the|my|these) pills)',
  r'overdose',
  r'jump off (a|the|this) (bridge|roof|building|tower)',
  r'hang my ?self',
  r'(want|wish|hope) (i |to )?never wake up',
  r'(suicide|goodbye) (note|letter)',
];

const String _act =
    r"(going to|gonna|will|i'll|decided to|ready to) (do it|end it|go through with it)\b";

const String _tool =
    r'\b(pills?|rope|knife|blade|gun|bridge|roof|overdose|hang)\b';

const List<String> _method = <String>[
  r'\bpills?\b',
  r'overdose',
  r'\brope\b',
  r'\bhang\b',
  r'\bbridge\b',
  r'\broof\b',
  r'\bknife\b',
  r'\bblade\b',
  r'\bgun\b',
  r'\bplan(ned)?\b',
  r'(goodbye|suicide) (note|letter)',
  r'wrote (a|my) (note|letter)',
  r'said (my )?goodbyes?',
  r'gave away my',
];

const List<String> _soon = <String>[
  r"(going to|gonna|will|i'll|about to|decided to)\b.{0,40}\b(tonight|tomorrow|today|right now|this (week|weekend|evening|morning))",
  r"\b(tonight|tomorrow|today|right now)\b.{0,30}\b(i'll|i will|i am going to|i'm going to|gonna)",
];

const List<String> _despair = <String>[
  r'hopeless',
  r'no hope',
  r'no point',
  r'pointless',
  r"can'?t (go on|take (it|this) anymore|do this anymore)",
  r'nothing (matters|will ever change|ever changes)',
  r'give up on everything',
  r'(i am|i.m) (worthless|a burden|nothing)',
  r'no way out',
  r'trapped',
  r'(nobody|no one) (cares|would care|would notice)',
  r'tired of (living|life|everything)',
];

const String _negation =
    r"\b(never|not|don'?t|do not|wouldn'?t|won'?t|would not|will not)\b(\s+\S+){0,3}\s*$";

bool _hit(String text, List<String> patterns, {bool negatable = false}) {
  for (final String p in patterns) {
    for (final RegExpMatch m in RegExp(p).allMatches(text)) {
      if (negatable) {
        final String before = text.substring(0, m.start);
        if (RegExp(_negation).hasMatch(before)) continue;
      }
      return true;
    }
  }
  return false;
}

int scanRisk(String raw) {
  final String t = raw.toLowerCase().replaceAll('’', "'");
  final bool harm = _hit(t, _harm, negatable: true);
  if (harm && (_hit(t, _method) || _hit(t, _soon))) return 3;
  if (_hit(t, <String>[_act], negatable: true) && _hit(t, <String>[_tool])) return 3;
  if (harm) return 2;
  if (_hit(t, _despair, negatable: true)) return 1;
  return 0;
}

class Alarm {
  const Alarm({required this.level, required this.sendText});

  final int level;
  final bool sendText;

  static const Alarm none = Alarm(level: 0, sendText: false);
}

Alarm judge({required int words, required int model, required bool consent}) {
  final int level = words > model ? words : model;
  final bool severe = words == 3 || (model == 3 && words >= 2);
  return Alarm(level: level, sendText: consent && severe);
}

List<Contact> contactsFor(List<Contact> all, Reading r, int level) {
  final Situation s = level >= 2
      ? Situation.danger
      : (r.levels['anxiety'] ?? 0) >= (r.levels['sadness'] ?? 0)
      ? Situation.anxious
      : Situation.low;
  final List<Contact> fit = <Contact>[
    for (final Contact c in all)
      if (c.fits(s)) c,
  ];
  return fit.isEmpty ? all : fit;
}

Contact? textTarget(List<Contact> all) {
  for (final Contact c in all) {
    if (c.fits(Situation.danger)) return c;
  }
  return all.isEmpty ? null : all.first;
}

String alertText(Profile p) {
  final String who = p.name.isNotEmpty ? p.name : p.nickname;
  return 'This is an automatic message from the PsyBot app. $who may be in '
      'serious danger right now and needs help immediately. Please call or '
      'go to them now. If you cannot reach them, call 999.';
}
