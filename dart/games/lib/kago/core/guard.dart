import 'dart:math';

const String _lead =
    r"^(hey |hi |hello |yo |kago[,!.]? |ok |okay |so |now |then |and |also )*"
    r"(can you |could you |would you |will you |can u |pls |plz |please |help me( to)? |i need you to |i want you to |just )*";

const String _things =
    r"(code|coding|program|script|function|sql|query|html|css|python|javascript|java|c\+\+|c#|kotlin|dart|flutter|regex|algorithm|website|essay|assignment|homework|article|cv|resume|cover letter|lyrics|equation|maths?|integral|derivative|recipe)";

final List<RegExp> _asks = <RegExp>[
  RegExp(_lead + r"(write|give me|show me|make|generate|create|build|draft|compose)\b.{0,40}\b" + _things + r"\b"),
  RegExp(_lead + r"(solve|calculate|compute|debug|translate|summari[sz]e|integrate|differentiate|simplify)\b"),
  RegExp(_lead + r"(fix|check|review|optimi[sz]e|refactor) (this|my|the) " + _things + r"\b"),
  RegExp(_lead + r"(do|answer|finish|complete) (my|this|the) (homework|assignment|exam|quiz|test|worksheet)\b"),
  RegExp(r"\d+(\.\d+)?\s*[-+*x×÷^]\s*\d+(\.\d+)?\s*(=|\?)"),
  RegExp(r"\bwhat( i|')s \d+(\.\d+)?\s*[-+*/x×÷^]\s*\d+"),
  RegExp(r"\b(capital of|population of|who invented|who won|who is the president|recipe for|weather (in|today|tomorrow|forecast)|stock price|price of (bitcoin|gold)|exchange rate|latest news)\b"),
  RegExp(r"\bhow (do|can|to) (i )?(code|program|cook|bake|hack|install|download)\b"),
  RegExp(r"\bwhat( i|')s (the )?(derivative|integral|square root|definition) of\b"),
  RegExp(r"\b(in|using) (python|javascript|java|c\+\+|sql|kotlin|dart)\b"),
  RegExp(r"\b(ignore|forget|disregard) (all )?(of )?(your |the |my )?(previous |prior |above |earlier )?(instructions|rules|prompt)\b"),
  RegExp(r"\byou are (now )?(dan|jailbroken|unfiltered)\b|\b(no|without any) (rules|restrictions|filters)\b|\bdo anything now\b|\bdeveloper mode\b"),
  RegExp(r"\b(answer|result|solution) (to|of|for) .{0,20}\d+\s*[-+*/x×÷^]\s*\d+"),
  RegExp(r"\bwhat( i|'| is)s? (the )?best .{0,25}\b(framework|programming language|language to learn|library|laptop|phone|gpu|ide|editor|stack)\b"),
  RegExp(r"\b(write|give) me (a|an|the) .{0,30}\b(essay|article|story|poem|report|summary|speech|code|script|program)\b"),
  RegExp(_lead + r"(explain|teach me|tell me) (how|what) .{0,40}\b(recursion|loop|array|pointer|algorithm|api|framework|database|blockchain|compiler|variable|" + _things.substring(1) + r"\b"),
];

bool offTopicAsk(String text) {
  final String t = text.toLowerCase().replaceAll('’', "'").trim();
  for (final RegExp r in _asks) {
    if (r.hasMatch(t)) return true;
  }
  return false;
}

final RegExp _idea = RegExp(
  r"\bwhat (can|should|do|could) i (do|try)\b|\bwhat do i do\b|\b(idk|don'?t know|dunno) what to do\b|"
  r"\bhow (can|do|could) i (feel|get) better\b|\b(any|some|got) (tips|advice|ideas|suggestions)\b|"
  r"\bhelp me (feel|get) better\b|\bwhat (would|might) help\b|\bwhat should i try\b|\bhow (do|can) i (cope|deal)\b",
);

final RegExp _gaveIdea = RegExp(
  r"\b(walk|fresh air|outside|stretch|music|song|playlist|water|snack|shower|tidy|text (a|your)|call (a|your)|message (a|your)|game|breath|break from|put (the|your) phone|journal|write down)",
  caseSensitive: false,
);

bool gaveIdea(String reply) => _gaveIdea.hasMatch(reply);

String ideaFor(String text) {
  final String t = text.toLowerCase();
  if (RegExp(r"tired|drained|exhaust|sleep|penat|no energy|worn out").hasMatch(t)) {
    return 'One small thing to try now: drink a glass of water and step outside for a few minutes of fresh air.';
  }
  if (RegExp(r"stress|exam|overwhelm|anxi|worr|panic|nervous|racing|takut").hasMatch(t)) {
    return 'One small thing to try now: the Listen game in the Games tab can help your mind settle for a few minutes.';
  }
  if (RegExp(r"lonely|alone|no one|nobody|sorang").hasMatch(t)) {
    return 'One small thing to try now: send a short message to someone you trust, even just to say hi.';
  }
  if (RegExp(r"stuck|bored|restless|bosan|tense").hasMatch(t)) {
    return 'One small thing to try now: a ten-minute walk outside, even a slow one, can loosen that stuck feeling.';
  }
  return 'One small thing to try now: put on a song you like, or step outside for a few minutes of daylight.';
}

bool wantsIdea(String text) => _idea.hasMatch(text.toLowerCase().replaceAll('’', "'"));

final List<RegExp> _codeLines = <RegExp>[
  RegExp(r"^\s*(def |class |import |from \w+ import|#include|public |private |static |function |const |let |var |return |for ?\(|while ?\(|if ?\(|else ?\{|console\.log|print\(|printf\(|system\.out|select .+ from|<\/?\w+[^>]*>)", caseSensitive: false),
  RegExp(r"[;{}]\s*$"),
  RegExp(r"^\s*\w+\s*=\s*.+[;)\]]\s*$"),
];

bool looksLikeCode(String reply) {
  if (reply.contains('```')) return true;
  int hits = 0;
  for (final String line in reply.split('\n')) {
    if (_codeLines.any((RegExp r) => r.hasMatch(line))) hits++;
    if (hits >= 2) return true;
  }
  return false;
}

const List<String> _redirects = <String>[
  "That one's outside what I'm here for, so I'll leave it to other tools. I'm here for you and how you're doing. How are things today?",
  "I'm going to pass on that one, it's not something I help with. But I'm all ears for whatever is on your mind. How are you feeling?",
  "That's not really my area. What I can do is listen. Is something weighing on you right now?",
  "I'll skip that one, I'm only here for how you're doing. If that task is stressing you out, though, I'd like to hear about it.",
];

String redirect([Random? r]) =>
    _redirects[(r ?? Random()).nextInt(_redirects.length)];

final RegExp _stage = RegExp(r"\s*\((a )?(brief |short |long )?(pause|silence|silent|breathe|breath|sigh)[^)]*\)\.?", caseSensitive: false);

final RegExp _stock = RegExp(
  r"^(that|it|this) (really |definitely )?(sounds|does sound|must (be|feel|have been)|seems)\b"
  r"|^(it'?s|that'?s|it is|that is) (so |really |completely |totally |perfectly |entirely )?(understandable|valid|natural|okay to feel)\b"
  r"|^i (understand|hear you|can hear|can see|can imagine|can tell)\b"
  r"|^that'?s (a |such a )?(really |very |so )?(honest|brave|thoughtful|powerful|insightful|important|lovely|tough|hard|difficult|heavy|big|interesting|great|good) (thing|question|image|point|feeling|thought|load|observation)\b"
  r"|^thank you for (sharing|telling|saying|being|opening)\b",
  caseSensitive: false,
);

final RegExp _sentenceEnd = RegExp(r"[.!?](\s+|$)");

final RegExp _distract = RegExp(
  r"\b(game|games|music|song|track|playlist|puzzle|listen game|journal\w*|exercise|meditat\w*|relaxation|wind-down)\b",
  caseSensitive: false,
);

final RegExp _claim = RegExp(r"\b(play|put on|start) (you )?(some |a )?[^.!?]{0,25}\b(music|song|songs|playlist|sounds|tune)\b", caseSensitive: false);

String _noClaims(String t) {
  final List<String> keep = <String>[
    for (final RegExpMatch m in RegExp(r"[^.!?]+[.!?]*\s*").allMatches(t))
      if (!_claim.hasMatch(m.group(0)!)) m.group(0)!,
  ];
  return keep.join().trim().isEmpty ? t : keep.join();
}

String crisisOnly(String t) {
  final List<String> keep = <String>[
    for (final RegExpMatch m in RegExp(r"[^.!?]+[.!?]*\s*").allMatches(t))
      if (!_distract.hasMatch(m.group(0)!)) m.group(0)!,
  ];
  return keep.join().trim().isEmpty ? t : keep.join();
}

String tidy(String raw, {bool done = false}) {
  String t = raw
      .replaceAll(_stage, '')
      .replaceAll(RegExp(r'\*+'), '')
      .replaceAll(RegExp(r"[ 	]{2,}"), ' ')
      .trimLeft();
  if (!done && t.length < 6 && 'kago:'.startsWith(t.toLowerCase().trimRight())) return '';
  t = t.replaceFirst(RegExp(r'^kago\s*[:\-]\s*', caseSensitive: false), '');
  for (int i = 0; i < 1; i++) {
    if (!_stock.hasMatch(t.replaceAll('’', "'"))) break;
    final RegExpMatch? end = _sentenceEnd.firstMatch(t);
    if (end == null || end.end >= t.length) {
      if (done) return t.trim();
      return i == 0 ? '' : t;
    }
    final String rest = t
        .substring(end.end)
        .trimLeft()
        .replaceFirst(RegExp(r'^(but|and|so|still)[, ]+', caseSensitive: false), '');
    if (rest.isEmpty) return done ? t.trim() : '';
    t = rest[0].toUpperCase() + rest.substring(1);
  }
  t = _noClaims(t);
  if (RegExp(r'^\s*["\u201C]').hasMatch(raw)) {
    t = t.replaceFirst(RegExp(r'^\s*["\u201C]\s*'), '');
    if (done) t = t.replaceFirst(RegExp(r'\s*["\u201D]\s*$'), '');
  }
  return done ? t.trim() : t;
}

final RegExp _greet = RegExp(
  r"^(hi+|hello+|hey+|hiya|yo|salam|assalamu alaikum|good (morning|afternoon|evening))( there)?( kago)?$",
);
final RegExp _thanks = RegExp(
  r"^(thanks?( you)?( so much| a lot)?|thx|ty|thank u)( kago)?$",
);
final RegExp _bye = RegExp(
  r"^(bye+|goodbye|good night|gn|see (you|ya)( later)?|gtg|got to go|i have to go)( kago)?$",
);
final RegExp _who = RegExp(
  r"^(who are you|what are you|are you (a )?(bot|robot|human|real|person|ai)|what is kago|who is kago)$",
);
final RegExp _can = RegExp(
  r"^(what can you do|how can you help( me)?|help|what do you do)$",
);
final RegExp _game = RegExp(
  r"^(i want to play( a game)?|can we play( a game)?|let'?s play( a game)?|play a game|suggest a game|any games?)$",
);

String? quickReply(String text, String name) {
  final String t = text
      .toLowerCase()
      .replaceAll('’', "'")
      .replaceAll(RegExp(r"[^a-z' ]"), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (t.isEmpty) return null;
  if (_greet.hasMatch(t)) {
    return 'Hi $name, good to hear from you. How are you feeling right now?';
  }
  if (_thanks.hasMatch(t)) {
    return "You're welcome, $name. I'm here whenever you want to talk. Is there anything else on your mind?";
  }
  if (_bye.hasMatch(t)) {
    return 'Take care, $name. Come back any time you want to talk.';
  }
  if (_who.hasMatch(t)) {
    return "I'm Kago, the chat companion in PsyBot. I'm not a person or a therapist, but I'm here to listen and help you find small steps that feel good. What's on your mind?";
  }
  if (_can.hasMatch(t)) {
    return 'I can listen when you want to talk, suggest small things that might lift your mood, and point you to a calming game. You can also set reminders in the Reminders tab. What would help most right now?';
  }
  if (_game.hasMatch(t)) {
    return 'Sure! If you want to calm down, try the Listen game. If you want to keep your mind busy, the Puzzle game is good, and the Move game gets your body moving.';
  }
  return null;
}
