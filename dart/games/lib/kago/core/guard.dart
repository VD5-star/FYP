import 'dart:math';

const String _lead =
    r"^(hey |hi |hello |yo |kago[,!.]? |ok |okay |so |now )*"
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
];

bool offTopicAsk(String text) {
  final String t = text.toLowerCase().replaceAll('’', "'").trim();
  for (final RegExp r in _asks) {
    if (r.hasMatch(t)) return true;
  }
  return false;
}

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
