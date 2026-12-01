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

void main() {
  final DateTime t0 = DateTime(2026);
  DateTime at(int ms) => t0.add(Duration(milliseconds: ms));

  test('needs a few frames before it speaks', () {
    final FaceReader r = FaceReader()..add(shot('sad'), at: at(0));
    expect(r.reading, isNull);
  });

  test('a steady sad face reads as sad with high sadness', () {
    final FaceReader r = FaceReader();
    for (int i = 0; i < 10; i++) {
      r.add(shot('sad'), at: at(i * 500));
    }
    final FaceReading f = r.reading!;
    expect(f.emotion, 'sad');
    expect(f.levels['sadness'], greaterThan(6));
    expect(f.note, contains('sad'));
  });

  test('one odd frame while talking does not flip the reading', () {
    final FaceReader r = FaceReader();
    for (int i = 0; i < 10; i++) {
      r.add(shot(i == 5 ? 'surprise' : 'neutral', 0.5), at: at(i * 500));
    }
    expect(r.reading!.emotion, 'neutral');
  });

  test('weak surprise from a talking mouth loses to neutral', () {
    final FaceReader r = FaceReader();
    for (int i = 0; i < 8; i++) {
      final List<double> v = shot('surprise', 0.35);
      v[modelOrder.indexOf('neutral')] = 0.25;
      r.add(v, at: at(i * 500));
    }
    expect(r.reading!.emotion, 'neutral');
  });

  test('old frames fall out of the window', () {
    final FaceReader r = FaceReader();
    for (int i = 0; i < 8; i++) {
      r.add(shot('happy'), at: at(i * 500));
    }
    for (int i = 0; i < 8; i++) {
      r.add(shot('fear'), at: at(20000 + i * 500));
    }
    expect(r.reading!.emotion, 'fear');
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

  test('softmax sums to one', () {
    final double s = softmax(<double>[1, 2, 3]).fold(0, (double a, double b) => a + b);
    expect(s, closeTo(1, 1e-9));
  });
}
