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

class Head {
  Head({
    required this.mean,
    required this.std,
    required this.weights,
    required this.bias,
  });

  factory Head.fromJson(Map<String, Object?> j) {
    List<double> list(Object? v) => <double>[
      for (final Object? n in v! as List) (n! as num).toDouble(),
    ];
    return Head(
      mean: list(j['mean']),
      std: list(j['std']),
      weights: <List<double>>[for (final Object? r in j['w']! as List) list(r)],
      bias: list(j['b']),
    );
  }

  final List<double> mean;
  final List<double> std;
  final List<List<double>> weights;
  final List<double> bias;

  List<double> apply(List<double> logits) {
    final List<double> x = <double>[
      for (int i = 0; i < mean.length; i++) (logits[i] - mean[i]) / std[i],
    ];
    final List<double> z = <double>[
      for (int k = 0; k < bias.length; k++)
        bias[k] +
            <double>[for (int i = 0; i < x.length; i++) weights[k][i] * x[i]]
                .fold<double>(0, (double a, double b) => a + b),
    ];
    final List<double> p = softmax(z);
    return <double>[
      for (final String m in modelOrder)
        m == 'contempt' ? 0 : p[emotions.indexOf(m)],
    ];
  }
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
    required this.state,
    required this.shift,
  });

  final String state;
  final String shift;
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
    'state': state,
    'shift': shift,
  };

  String get note {
    final String trend = shift == 'steady'
        ? ''
        : ' Their mood has been $shift over the last half minute.';
    return 'They look ${states[state]}$trend';
  }
}

double _round(double v) => double.parse(v.toStringAsFixed(3));

class FaceReader {
  FaceReader({
    this.window = const Duration(seconds: 30),
    this.neutralWeight = 2.0,
    this.minFrames = 8,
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
    final int half = _shots.length ~/ 2;
    final double early = _tone(_shots.sublist(0, half));
    final double late = _tone(_shots.sublist(half));
    final String shift = late - early > 0.15
        ? 'brightening'
        : early - late > 0.15
        ? 'darkening'
        : 'steady';
    return FaceReading(
      state: stateOf(share),
      shift: shift,
      emotion: top,
      confidence: share[top]!,
      emotions: share,
      levels: levelsFrom(share),
      frames: _shots.length,
    );
  }
}

double _tone(List<Shot> shots) {
  if (shots.isEmpty) return 0;
  double t = 0;
  for (final Shot s in shots) {
    t +=
        s.probs['happy']! -
        s.probs['sad']! -
        s.probs['fear']! -
        s.probs['anger']! * 0.7 -
        s.probs['disgust']! * 0.5;
  }
  return t / shots.length;
}

const Map<String, String> states = <String, String>{
  'calm': 'calm.',
  'happy': 'happy and at ease.',
  'sad': 'sad.',
  'anxious': 'anxious or on edge.',
  'distressed': 'distressed, sad and scared together.',
  'frustrated': 'frustrated or annoyed.',
  'upset': 'upset, hurt and angry together.',
  'tense': 'tense, scared and angry together.',
  'flat': 'flat and withdrawn, with little expression.',
  'mixed': 'mixed, with no clear feeling.',
};

String stateOf(Map<String, double> s) {
  final double sad = s['sad']!;
  final double fear = s['fear']! + s['surprise']! * 0.5;
  final double anger = s['anger']! + s['disgust']!;
  final double happy = s['happy']!;
  bool both(double a, double b) =>
      a >= 0.3 && b >= 0.3 && math.min(a, b) >= 0.8 * math.max(a, b);
  if (both(sad, fear)) return 'distressed';
  if (both(sad, anger)) return 'upset';
  if (both(fear, anger)) return 'tense';
  if (happy >= 0.35) return 'happy';
  if (sad >= 0.25) return 'sad';
  if (fear >= 0.25) return 'anxious';
  if (anger >= 0.25) return 'frustrated';
  if (s['neutral']! >= 0.75 && happy < 0.04) return 'flat';
  if (s['neutral']! >= 0.5) return 'calm';
  return 'mixed';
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
