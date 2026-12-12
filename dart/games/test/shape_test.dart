import 'package:flutter_test/flutter_test.dart';
import 'package:psybot_games/kago/core/llm.dart';
import 'package:psybot_games/kago/core/cheer.dart';
import 'package:psybot_games/kago/core/data.dart';
import 'package:psybot_games/kago/core/guard.dart';
import 'package:psybot_games/kago/core/local.dart';
import 'package:psybot_games/kago/core/prompts.dart' as prompts;
import 'package:psybot_games/kago/core/safety.dart';

void main() {
  List<String> roles(List<Turn> t) => <String>[for (final Turn x in t) x.role];

  test('greeting before the first user message moves into the system turn', () {
    final List<Turn> out = Mind.shape(const <Turn>[
      Turn('system', 'rules'),
      Turn('assistant', 'Hi, I am Kago.'),
      Turn('user', 'I cannot sleep.'),
    ]);
    expect(roles(out), <String>['system', 'user']);
    expect(out.first.text, contains('Hi, I am Kago.'));
  });

  test('turns from the same side are joined so roles alternate', () {
    final List<Turn> out = Mind.shape(const <Turn>[
      Turn('system', 'a'),
      Turn('system', 'b'),
      Turn('user', 'one'),
      Turn('assistant', 'two'),
      Turn('assistant', 'Welcome back.'),
      Turn('user', 'three'),
      Turn('user', 'four'),
    ]);
    expect(roles(out), <String>['system', 'user', 'assistant', 'user']);
    expect(out.first.text, 'a\n\nb');
    expect(out[2].text, 'two\n\nWelcome back.');
    expect(out.last.text, 'three\n\nfour');
  });

  test('WhatsApp link uses the international number and the message', () {
    expect(
      whatsappLink('012-345 6789', 'Hi there'),
      'https://wa.me/60123456789?text=Hi%20there',
    );
    expect(
      whatsappLink('+966 50 123 4567', 'x'),
      'https://wa.me/966501234567?text=x',
    );
    expect(
      whatsappLink('0060123456789', 'x'),
      'https://wa.me/60123456789?text=x',
    );
  });

  test('a reply wrapped in quotation marks loses them', () {
    expect(
      tidy('\u201CUgh, exams are rough. How are you?\u201D', done: true),
      'Ugh, exams are rough. How are you?',
    );
    expect(tidy('"Hello there."', done: true), 'Hello there.');
    expect(tidy('She said "go".', done: true), 'She said "go".');
  });

  test('chat keeps the persona fixed and moves the changing notes to the last message', () {
    final List<Turn> out = Mind.steady(const <Turn>[
      Turn('system', '${prompts.persona}\nAbout the person: tired today.'),
      Turn('assistant', 'Hi.'),
      Turn('user', 'one'),
      Turn('assistant', 'two'),
      Turn('user', 'three'),
    ]);
    expect(out.first.text, prompts.persona);
    expect(roles(out), <String>['system', 'user', 'assistant', 'user']);
    expect(out[1].text, 'one');
    expect(out.last.text, contains('tired today'));
    expect(out.last.text, contains('You already said to them: "Hi."'));
    expect(out.last.text, endsWith('three'));
  });

  test('every few days repeats from the start day at each time', () {
    final Ping x = Ping(everyDays: 3, times: <int>[9 * 60, 21 * 60], from: DateTime(2026, 12, 1));
    final List<DateTime> at = x.between(DateTime(2026, 12, 1), DateTime(2026, 12, 8, 23));
    expect(at, <DateTime>[
      DateTime(2026, 12, 1, 9),
      DateTime(2026, 12, 1, 21),
      DateTime(2026, 12, 4, 9),
      DateTime(2026, 12, 4, 21),
      DateTime(2026, 12, 7, 9),
      DateTime(2026, 12, 7, 21),
    ]);
    expect(x.when, 'Every 3 days at 9:00 AM, 9:00 PM');
  });

  test('weekday reminders fall on the chosen days only', () {
    final Ping x = Ping(weekdays: <int>{1, 5}, times: <int>[20 * 60]);
    final List<DateTime> at = x.between(DateTime(2026, 12, 7), DateTime(2026, 12, 14, 23));
    expect(at.map((DateTime d) => d.weekday).toList(), <int>[1, 5, 1]);
    expect(x.when, 'Every Mon, Fri at 8:00 PM');
  });

  test('the plan holds encouragement and reminders in time order with unique ids', () {
    final Profile p = Profile(nickname: 'a', age: 20)
      ..cheer = true
      ..pings.add(Ping(everyDays: 2, times: <int>[12 * 60], reach: true, from: DateTime(2026, 12, 7)));
    final List<Planned> out = plan(p, DateTime(2026, 12, 7, 10), days: 3);
    expect(out.first.at, DateTime(2026, 12, 7, 12));
    expect(out.first.body, pingReach);
    expect(out.where((Planned x) => mornings.contains(x.body)).length, 3);
    expect(out.where((Planned x) => evenings.contains(x.body)).length, 3);
    expect(out.map((Planned x) => x.id).toSet().length, out.length);
    for (int i = 1; i < out.length; i++) {
      expect(out[i].at.isBefore(out[i - 1].at), isFalse);
    }
    expect(plan(Profile(nickname: 'a', age: 20), DateTime(2026, 12, 7)), isEmpty);
  });

  test('a request for ideas is spotted and gets a direct note', () {
    expect(wantsIdea('I feel stuck and low today, what can I do'), isTrue);
    expect(wantsIdea('idk what to do anymore'), isTrue);
    expect(wantsIdea('any tips for sleep?'), isTrue);
    expect(wantsIdea('I had a long day'), isFalse);
    final List<Turn> out = Mind.steady(const <Turn>[
      Turn('system', prompts.persona),
      Turn('user', 'what should I do'),
    ]);
    expect(out.last.text, endsWith(prompts.ideaNow));
    expect(gaveIdea('Maybe a short walk would help?'), isTrue);
    expect(gaveIdea('What feels like the biggest hurdle?'), isFalse);
    expect(ideaFor('I am so tired'), contains('water'));
    expect(ideaFor('exams are stressing me'), contains('the Listen game'));
    expect(ideaFor('I feel stuck'), contains('walk'));
    expect(out.last.text, contains(prompts.replyRules));
  });

  test('short common messages get an instant reply', () {
    expect(quickReply('Hi!', 'Sam'), contains('Sam'));
    expect(quickReply('thank you so much', 'Sam'), contains('welcome'));
    expect(quickReply('bye', 'Sam'), contains('Take care'));
    expect(quickReply('who are you?', 'Sam'), contains('Kago'));
    expect(quickReply('I want to play a game', 'Sam'), contains('the Listen game'));
    expect(quickReply('hi, I feel awful today', 'Sam'), isNull);
    expect(quickReply('thanks but it did not help', 'Sam'), isNull);
  });
}
