import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:llamadart/llamadart.dart';

import 'guard.dart';
import 'llm.dart';
import 'prompts.dart' as prompts;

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
      'hf://unsloth/gemma-3-1b-it-GGUF/gemma-3-1b-it-Q4_0.gguf',
      721918496,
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
  bool _quiet = false;
  bool _bumped = false;

  bool readyFor(Weights w) => _engine != null && _weights?.key == w.key;

  void stop() => _engine?.cancelGeneration();

  static final List<LlamaChatMessage> _opening = <LlamaChatMessage>[
    LlamaChatMessage.fromText(role: LlamaChatRole.system, text: prompts.persona),
    LlamaChatMessage.fromText(role: LlamaChatRole.user, text: 'Hi'),
  ];

  static String? _dir;

  static String? primedFile(Weights w) {
    final String? dir = _dir;
    if (dir == null) return null;
    int h = 0x811c9dc5;
    for (final int c in '${w.source}\n${prompts.persona}'.codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0xffffffff;
    }
    return '$dir/kago-${h.toRadixString(16)}.state';
  }

  Future<void> warm(Weights w) async {
    final void Function() release = await _hold();
    try {
      final LlamaEngine e = await load(w, cachedOnly: true);
      final Stopwatch clock = Stopwatch()..start();
      final String? path = e.supportsStatePersistence ? primedFile(w) : null;
      if (path != null && File(path).existsSync()) {
        try {
          await e.stateLoadFile(path, tokenCapacity: params.contextSize);
          debugPrint('KAGO warm: restored in ${clock.elapsedMilliseconds}ms');
          return;
        } catch (_) {
          try {
            File(path).deleteSync();
          } catch (_) {}
        }
      }
      await e
          .create(
            _opening,
            params: const GenerationParams(maxTokens: 1, temp: 0.1),
          )
          .textDeltas()
          .drain<void>();
      debugPrint('KAGO warm: read in ${clock.elapsedMilliseconds}ms');
      if (path == null) return;
      final List<int> tokens =
          await e.tokenize((await e.chatTemplate(_opening)).prompt);
      await e.stateSaveFile(path, tokens: tokens);
    } catch (_) {
    } finally {
      release();
    }
  }

  static void keepIn(String dir) {
    DefaultModelDownloadManager.globalCacheDirectory = dir;
    _dir = dir;
  }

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
    bool urgent = true,
  }) async* {
    if (urgent && _quiet) {
      _bumped = true;
      _engine?.cancelGeneration();
    }
    final void Function() release = await _hold();
    _quiet = !urgent;
    _bumped = false;
    final Stopwatch clock = Stopwatch()..start();
    int pieces = 0;
    int first = -1;
    try {
      final LlamaEngine e = await load(w, cachedOnly: true);
      final int loaded = clock.elapsedMilliseconds;
      await for (final String piece in e
          .create(
            <LlamaChatMessage>[
              for (final Turn t in urgent ? steady(turns) : quiet(turns))
                LlamaChatMessage.fromText(role: _role(t.role), text: t.text),
            ],
            params: GenerationParams(maxTokens: maxTokens, temp: temperature),
            responseFormat: format,
          )
          .textDeltas()) {
        if (first < 0) first = clock.elapsedMilliseconds;
        pieces++;
        yield piece;
      }
      if (!urgent && _bumped) {
        throw StateError('read stopped for a new message');
      }
      debugPrint(
        'KAGO ${urgent ? 'chat' : 'read'}: load ${loaded}ms, '
        'first ${first}ms, total ${clock.elapsedMilliseconds}ms, $pieces pieces',
      );
    } finally {
      _quiet = false;
      release();
    }
  }

  static List<Turn> quiet(List<Turn> turns) {
    final List<Turn> t = shape(turns);
    if (t.isEmpty || t.first.role != 'system') return t;
    if (!t.first.text.startsWith(prompts.persona)) return t;
    return <Turn>[Turn('system', prompts.persona), ...t.sublist(1)];
  }

  static List<Turn> steady(List<Turn> turns) {
    final List<Turn> t = shape(turns);
    if (t.length < 2 || t.first.role != 'system' || t.last.role != 'user') {
      return t;
    }
    final String all = t.first.text;
    if (!all.startsWith(prompts.persona)) return t;
    final String notes = all.substring(prompts.persona.length).trim();
    return <Turn>[
      Turn('system', prompts.persona),
      ...t.sublist(1, t.length - 1),
      Turn(
        'user',
        '[Private notes for you, never quote them]\n'
            '${notes.isEmpty ? '' : '$notes\n'}'
            '${prompts.replyRules}\n\n'
            '[Their message]\n${t.last.text}'
            '${wantsIdea(t.last.text) ? '\n\n[Reminder] ${prompts.ideaNow}' : ''}',
      ),
    ];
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
      mind.stream(weights, turns, temperature: temperature, maxTokens: 200);

  @override
  Future<String> json(List<Turn> turns) async {
    final String raw = await mind
        .stream(
          weights,
          turns,
          temperature: 0.1,
          maxTokens: 260,
          format: const <String, dynamic>{'type': 'json_object'},
          urgent: false,
        )
        .join();
    final int a = raw.indexOf('{');
    final int b = raw.lastIndexOf('}');
    return a >= 0 && b > a ? raw.substring(a, b + 1) : '{}';
  }

  @override
  Future<bool> alive() async => mind.readyFor(weights);
}
