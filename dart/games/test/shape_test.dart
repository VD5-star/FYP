import 'package:flutter_test/flutter_test.dart';
import 'package:psybot_games/kago/core/llm.dart';
import 'package:psybot_games/kago/core/local.dart';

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
}
