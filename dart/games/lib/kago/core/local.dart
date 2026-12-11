import 'dart:async';

import 'package:llamadart/llamadart.dart';

import 'llm.dart';

class Weights {
  const Weights(this.key, this.label, this.source, this.bytes);

  final String key;
  final String label;
  final String source;
  final int bytes;

  int get megabytes => (bytes / 1000000).round();

  static const List<Weights> all = <Weights>[
    Weights(
      'gemma3:1b',
      'Gemma 3 1B',
      'hf://ggml-org/gemma-3-1b-it-GGUF/gemma-3-1b-it-Q4_K_M.gguf',
      806058240,
    ),
    Weights(
      'gemma3:4b',
      'Gemma 3 4B',
      'hf://ggml-org/gemma-3-4b-it-GGUF/gemma-3-4b-it-Q4_K_M.gguf',
      2489757856,
    ),
  ];

  static Weights of(String key) =>
      all.firstWhere((Weights w) => w.key == key, orElse: () => all.first);
}

class Mind {
  Mind._();

  static final Mind instance = Mind._();

  static const ModelParams params = ModelParams(
    contextSize: 4096,
    device: ComputeDevice.cpu,
  );

  LlamaEngine? _engine;
  Weights? _weights;
  Future<LlamaEngine>? _loading;
  Future<void> _tail = Future<void>.value();

  bool readyFor(Weights w) => _engine != null && _weights?.key == w.key;

  static void keepIn(String dir) =>
      DefaultModelDownloadManager.globalCacheDirectory = dir;

  Future<bool> stored(Weights w) async {
    if (readyFor(w)) return true;
    try {
      await DefaultModelDownloadManager().ensureModel(
        ModelSource.parse(w.source),
        options: ModelLoadOptions(cachePolicy: ModelCachePolicy.cacheOnly),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> wake(Weights w) async {
    try {
      await load(w, cachedOnly: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<LlamaEngine> load(
    Weights w, {
    bool cachedOnly = false,
    void Function(int got, int total)? onProgress,
  }) {
    final LlamaEngine? e = _engine;
    if (e != null && _weights?.key == w.key) {
      return Future<LlamaEngine>.value(e);
    }
    return _loading ??= _open(w, cachedOnly, onProgress).whenComplete(() {
      _loading = null;
    });
  }

  Future<LlamaEngine> _open(
    Weights w,
    bool cachedOnly,
    void Function(int got, int total)? onProgress,
  ) async {
    final LlamaEngine? old = _engine;
    _engine = null;
    _weights = null;
    if (old != null) await old.dispose();
    final LlamaEngine e = await LlamaEngine.load(
      LlamaModel(ModelSource.parse(w.source)),
      params: params,
      download: ModelLoadOptions(
        cachePolicy: cachedOnly
            ? ModelCachePolicy.cacheOnly
            : ModelCachePolicy.preferCached,
      ),
      onProgress: onProgress == null
          ? null
          : (ModelDownloadProgress p) =>
                onProgress(p.receivedBytes, p.totalBytes ?? w.bytes),
    );
    _engine = e;
    _weights = w;
    return e;
  }

  Future<void Function()> _hold() async {
    final Future<void> before = _tail;
    final Completer<void> mine = Completer<void>();
    _tail = mine.future;
    await before;
    return mine.complete;
  }

  Stream<String> stream(
    Weights w,
    List<Turn> turns, {
    required double temperature,
    required int maxTokens,
    Map<String, dynamic>? format,
  }) async* {
    final void Function() release = await _hold();
    try {
      final LlamaEngine e = await load(w, cachedOnly: true);
      yield* e
          .create(
            <LlamaChatMessage>[
              for (final Turn t in shape(turns))
                LlamaChatMessage.fromText(role: _role(t.role), text: t.text),
            ],
            params: GenerationParams(maxTokens: maxTokens, temp: temperature),
            responseFormat: format,
          )
          .textDeltas();
    } finally {
      release();
    }
  }

  static List<Turn> shape(List<Turn> turns) {
    final List<String> rules = <String>[];
    final List<Turn> talk = <Turn>[];
    for (final Turn t in turns) {
      if (t.role == 'system') {
        rules.add(t.text);
      } else if (talk.isNotEmpty && talk.last.role == t.role) {
        talk.last = Turn(t.role, '${talk.last.text}\n\n${t.text}');
      } else {
        talk.add(t);
      }
    }
    while (talk.isNotEmpty && talk.first.role == 'assistant') {
      rules.add('You already said to them: "${talk.removeAt(0).text}"');
    }
    return <Turn>[
      if (rules.isNotEmpty) Turn('system', rules.join('\n\n')),
      ...talk,
    ];
  }

  static LlamaChatRole _role(String r) => switch (r) {
    'system' => LlamaChatRole.system,
    'assistant' => LlamaChatRole.assistant,
    _ => LlamaChatRole.user,
  };
}

class OnDevice implements Llm {
  OnDevice(this.weights, {Mind? mind}) : mind = mind ?? Mind.instance;

  final Weights weights;
  final Mind mind;

  @override
  Stream<String> chat(List<Turn> turns, {double temperature = 0.7}) =>
      mind.stream(weights, turns, temperature: temperature, maxTokens: 400);

  @override
  Future<String> json(List<Turn> turns) async {
    final String raw = await mind
        .stream(
          weights,
          turns,
          temperature: 0.1,
          maxTokens: 260,
          format: const <String, dynamic>{'type': 'json_object'},
        )
        .join();
    final int a = raw.indexOf('{');
    final int b = raw.lastIndexOf('}');
    return a >= 0 && b > a ? raw.substring(a, b + 1) : '{}';
  }

  @override
  Future<bool> alive() async => mind.readyFor(weights);
}
