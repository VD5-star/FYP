import 'package:flutter_test/flutter_test.dart';
import 'package:psybot_games/kago/core/llm.dart';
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
}
