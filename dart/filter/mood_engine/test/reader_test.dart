import 'package:mood_engine/mood_engine.dart';
import 'package:test/test.dart';

List<double> shot(String e, [double p = 0.8]) {
  final List<double> v = List<double>.filled(
    modelOrder.length,
    (1 - p) / (modelOrder.length - 1),
  );
  v[modelOrder.indexOf(e)] = p;
  return v;
}

List<double> mix(Map<String, double> parts) {
  final double rest = 1 - parts.values.fold(0, (double a, double b) => a + b);
  final List<double> v = List<double>.filled(
    modelOrder.length,
    rest / (modelOrder.length - parts.length),
  );
  parts.forEach((String k, double p) => v[modelOrder.indexOf(k)] = p);
  return v;
}

void main() {
  final DateTime t0 = DateTime(2026);
  DateTime at(int ms) => t0.add(Duration(milliseconds: ms));

  FaceReader feed(List<double> Function(int i) f, {int n = 20}) {
    final FaceReader r = FaceReader();
    for (int i = 0; i < n; i++) {
      r.add(f(i), at: at(i * 1000));
    }
    return r;
  }

  test('needs a few frames before it speaks', () {
    final FaceReader r = FaceReader()..add(shot('sad'), at: at(0));
    expect(r.reading, isNull);
  });

  test('a steady sad face reads as sad', () {
    final FaceReading f = feed((_) => shot('sad')).reading!;
    expect(f.emotion, 'sad');
    expect(f.state, 'sad');
    expect(f.levels['sadness'], greaterThan(6));
    expect(f.shift, 'steady');
  });

  test('a few odd frames while talking do not flip the reading', () {
    final FaceReading f = feed(
      (int i) => shot(i % 7 == 3 ? 'surprise' : 'neutral', 0.5),
    ).reading!;
    expect(f.emotion, 'neutral');
    expect(f.state, 'calm');
  });

  test('weak surprise from a talking mouth loses to neutral', () {
    final FaceReading f = feed(
      (_) => mix(<String, double>{'surprise': 0.35, 'neutral': 0.25}),
    ).reading!;
    expect(f.emotion, 'neutral');
  });

  test('sad and scared together read as distressed', () {
    final FaceReading f = feed(
      (_) => mix(<String, double>{'sad': 0.4, 'fear': 0.4}),
    ).reading!;
    expect(f.state, 'distressed');
    expect(f.note, contains('distressed'));
  });

  test('sad and angry together read as upset', () {
    final FaceReading f = feed(
      (_) => mix(<String, double>{'sad': 0.4, 'anger': 0.4}),
    ).reading!;
    expect(f.state, 'upset');
  });

  test('a face that falls during the half minute is darkening', () {
    final FaceReading f = feed((int i) => shot(i < 10 ? 'happy' : 'sad'))
        .reading!;
    expect(f.shift, 'darkening');
    expect(f.note, contains('darkening'));
  });

  test('frames older than half a minute fall out', () {
    final FaceReader r = FaceReader();
    for (int i = 0; i < 20; i++) {
      r.add(shot('happy'), at: at(i * 1000));
    }
    for (int i = 0; i < 20; i++) {
      r.add(shot('fear'), at: at(60000 + i * 1000));
    }
    expect(r.reading!.emotion, 'fear');
    expect(r.reading!.state, 'anxious');
    expect(r.reading!.levels['anxiety'], greaterThan(6));
  });

  test('small or turned faces are skipped', () {
    final FaceReader r = FaceReader();
    expect(r.add(shot('sad'), at: at(0), faceSize: 30), isFalse);
    expect(r.add(shot('sad'), at: at(0), turn: 60), isFalse);
    expect(r.frames, 0);
  });

  test('contempt folds into disgust', () {
    expect(fromModel(shot('contempt'))['disgust'], greaterThan(0.8));
  });

  test('a head maps logits to the seven emotions', () {
    final Head h = Head(
      mean: List<double>.filled(8, 0),
      std: List<double>.filled(8, 1),
      weights: <List<double>>[
        for (int k = 0; k < 7; k++)
          <double>[for (int i = 0; i < 8; i++) k == 2 && i == 6 ? 5 : 0],
      ],
      bias: List<double>.filled(7, 0),
    );
    final List<double> p = h.apply(<double>[0, 0, 0, 0, 0, 0, 3, 0]);
    expect(p[modelOrder.indexOf('sad')], greaterThan(0.9));
    expect(p[modelOrder.indexOf('contempt')], 0);
  });

  test('softmax sums to one', () {
    final double s = softmax(<double>[1, 2, 3])
        .fold(0, (double a, double b) => a + b);
    expect(s, closeTo(1, 1e-9));
  });
}
