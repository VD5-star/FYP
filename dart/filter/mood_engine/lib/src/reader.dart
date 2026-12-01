import 'dart:math' as math;

const List<String> modelOrder = <String>[
  'anger',
  'contempt',
  'disgust',
  'fear',
  'happy',
  'neutral',
  'sad',
  'surprise',
];

const List<String> emotions = <String>[
  'neutral',
  'happy',
  'sad',
  'surprise',
  'fear',
  'disgust',
  'anger',
];

const List<double> imageMean = <double>[0.485, 0.456, 0.406];
const List<double> imageStd = <double>[0.229, 0.224, 0.225];
const int imageSize = 224;

List<double> softmax(List<double> logits) {
  final double top = logits.reduce(math.max);
  final List<double> e = <double>[
    for (final double v in logits) math.exp(v - top),
  ];
  final double sum = e.fold(0, (double a, double b) => a + b);
  return <double>[for (final double v in e) v / sum];
}

Map<String, double> fromModel(List<double> probs) {
  final Map<String, double> out = <String, double>{
    for (final String e in emotions) e: 0,
  };
  for (int i = 0; i < modelOrder.length && i < probs.length; i++) {
    final String k = modelOrder[i] == 'contempt' ? 'disgust' : modelOrder[i];
    out[k] = out[k]! + probs[i];
  }
  return out;
}

class Shot {
  const Shot(this.at, this.probs, this.weight);

  final DateTime at;
  final Map<String, double> probs;
  final double weight;
}

class FaceReading {
  const FaceReading({
    required this.emotion,
    required this.confidence,
    required this.emotions,
    required this.levels,
    required this.frames,
  });

  final String emotion;
  final double confidence;
  final Map<String, double> emotions;
  final Map<String, double> levels;
  final int frames;

  Map<String, Object?> toJson() => <String, Object?>{
    'emotion': emotion,
    'confidence': _round(confidence),
    'emotions': <String, double>{
      for (final MapEntry<String, double> e in emotions.entries)
        e.key: _round(e.value),
    },
    'levels': levels,
    'frames': frames,
  };

  String get note {
    final List<String> rest = <String>[
      for (final MapEntry<String, double> e in emotions.entries)
        if (e.key != emotion && e.key != 'neutral' && e.value >= 0.2) e.key,
    ];
    final String main = emotion == 'neutral'
        ? 'mostly calm or neutral'
        : 'mostly $emotion';
    final String also = rest.isEmpty ? '' : ', some ${rest.join(' and ')}';
    return 'Their face lately looks $main$also.';
  }
}

double _round(double v) => double.parse(v.toStringAsFixed(3));

class FaceReader {
  FaceReader({
    this.window = const Duration(seconds: 6),
    this.neutralWeight = 2.0,
    this.minFrames = 4,
    this.minFace = 60,
    this.maxTurn = 35,
  });

  final Duration window;
  final double neutralWeight;
  final int minFrames;
  final double minFace;
  final double maxTurn;
  final List<Shot> _shots = <Shot>[];

  int get frames => _shots.length;

  bool add(
    List<double> modelProbs, {
    required DateTime at,
    double faceSize = 100,
    double turn = 0,
  }) {
    if (faceSize < minFace || turn.abs() > maxTurn) return false;
    final double weight = (1 - turn.abs() / 45).clamp(0.2, 1.0);
    _shots.add(Shot(at, fromModel(modelProbs), weight));
    _shots.removeWhere((Shot s) => at.difference(s.at) > window);
    return true;
  }

  void clear() => _shots.clear();

  FaceReading? get reading {
    if (_shots.length < minFrames) return null;
    final Map<String, double> sum = <String, double>{
      for (final String e in emotions) e: 0,
    };
    double total = 0;
    for (final Shot s in _shots) {
      for (final String e in emotions) {
        sum[e] = sum[e]! + s.probs[e]! * s.weight;
      }
      total += s.weight;
    }
    final Map<String, double> scored = <String, double>{
      for (final String e in emotions)
        e: sum[e]! / total * (e == 'neutral' ? neutralWeight : 1),
    };
    final double all = scored.values.fold(0, (double a, double b) => a + b);
    final Map<String, double> share = <String, double>{
      for (final String e in emotions) e: scored[e]! / all,
    };
    String top = emotions.first;
    for (final String e in emotions) {
      if (share[e]! > share[top]!) top = e;
    }
    return FaceReading(
      emotion: top,
      confidence: share[top]!,
      emotions: share,
      levels: levelsFrom(share),
      frames: _shots.length,
    );
  }
}

Map<String, double> levelsFrom(Map<String, double> s) {
  double cap(double v) =>
      double.parse((v * 10).clamp(0, 10).toStringAsFixed(1));
  return <String, double>{
    'anxiety': cap(s['fear']! * 1.6 + s['surprise']! * 0.4),
    'sadness': cap(s['sad']! * 1.6),
    'stress': cap(s['anger']! * 1.2 + s['disgust']! + s['fear']! * 0.4),
    'joy': cap(s['happy']! * 1.4),
  };
}
