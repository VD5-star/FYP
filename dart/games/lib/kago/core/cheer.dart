import 'data.dart';

const List<String> mornings = <String>[
  'Good morning. One small step today is enough.',
  'Morning! Try to get a little daylight and fresh air today.',
  'A new day, a fresh start. Be kind to yourself today.',
  'Good morning. A glass of water and a short stretch is a good start.',
  'You got through yesterday. You can get through today too.',
  'Morning! Pick one thing you are looking forward to today.',
  'Good morning. You do not have to do everything, just the next thing.',
  'Start slow today. Breathe in, breathe out, and go gently.',
  'Morning! A short walk can clear the head. Maybe later today?',
  'Good morning. You matter, today and every day.',
  'Today does not have to be perfect to be a good day.',
  'Morning! Send a hello to someone you like today.',
  'Good morning. Notice one good thing today, however small.',
  'New day. Whatever yesterday was, today can be lighter.',
];

const List<String> evenings = <String>[
  'Well done for getting through today. Rest now.',
  'Evening. What is one thing that went okay today?',
  'Time to slow down. Put the phone away a little before bed.',
  'You did enough today. Let the rest wait until tomorrow.',
  'Good evening. Some calm music might help you unwind.',
  'If today was hard, that is okay. Tomorrow is a new start.',
  'Evening. Be proud of the small things you did today.',
  'Wind down gently tonight. A warm shower can help you sleep.',
  'Good evening. If something is on your mind, Kago is here to listen.',
  'Rest is not lazy. Your mind and body need it.',
  'Before sleep, think of one person or thing you are grateful for.',
  'Good evening. You made it through another day.',
  'Let go of what you could not finish today. It can wait.',
  'Sleep well tonight. You deserve a good rest.',
];

const String pingTalk = 'Kago is here. Want to talk about how you are doing?';
const String pingReach =
    'Is there someone you could message or call today? A short hello can help.';

class Planned {
  const Planned(this.id, this.at, this.body);

  final int id;
  final DateTime at;
  final String body;
}

const int firstPlanId = 100;
const int lastPlanId = 499;

List<Planned> plan(Profile p, DateTime now, {int days = 21}) {
  final DateTime end = now.add(Duration(days: days));
  final List<(DateTime, String)> all = <(DateTime, String)>[];
  if (p.cheer) {
    for (int d = 0; d <= days; d++) {
      final DateTime day = DateTime(now.year, now.month, now.day + d);
      final int n = day.difference(DateTime(2026)).inDays.abs();
      for (final (int, List<String>) slot in <(int, List<String>)>[
        (p.cheerAm, mornings),
        (p.cheerPm, evenings),
      ]) {
        final DateTime at = DateTime(
          day.year,
          day.month,
          day.day,
          slot.$1 ~/ 60,
          slot.$1 % 60,
        );
        if (at.isAfter(now) && !at.isAfter(end)) {
          all.add((at, slot.$2[n % slot.$2.length]));
        }
      }
    }
  }
  for (final Ping x in p.pings) {
    if (!x.valid) continue;
    for (final DateTime at in x.between(now, end)) {
      all.add((at, x.reach ? pingReach : pingTalk));
    }
  }
  all.sort(((DateTime, String) a, (DateTime, String) b) => a.$1.compareTo(b.$1));
  final List<Planned> out = <Planned>[];
  for (final (DateTime, String) e in all) {
    if (firstPlanId + out.length > lastPlanId) break;
    out.add(Planned(firstPlanId + out.length, e.$1, e.$2));
  }
  return out;
}
