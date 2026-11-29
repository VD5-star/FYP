import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';

import 'synth.dart';

const Duration fadeIn = Duration(milliseconds: 1400);
const Duration fadeBack = Duration(milliseconds: 400);
const Duration fadeOut = Duration(milliseconds: 160);

class AudioEngine {
  AudioEngine({int volume = volDefault, this.smooth = false})
    : _volume = volume.clamp(volMin, volMax);

  final bool smooth;

  final SoLoud _soloud = SoLoud.instance;
  final Map<String, AudioSource> _sources = <String, AudioSource>{};
  final Map<String, SoundHandle> _loops = <String, SoundHandle>{};
  final Map<String, double> _loopLevel = <String, double>{};
  int _volume;
  bool _ready = false;
  bool _failed = false;
  int _seq = 0;

  bool get ready => _ready;
  bool get failed => _failed;
  int get volume => _volume;
  bool get muted => _failed || _volume <= volMin;
  String get levelName => _volume <= volMin ? 'off' : '$_volume';

  Future<bool> init() async {
    if (_ready) return true;
    try {
      if (_soloud.isInitialized) _soloud.deinit();
      await _soloud.init(
        sampleRate: sampleRate,
        channels: Channels.stereo,
        bufferSize: smooth ? 8192 : 2048,
        lowLatency: !smooth,
      );
      _soloud.setAudioDeviceIdleTimeout(null);
      _soloud.setGlobalVolume(volumeCurve(_volume));
      _ready = true;
    } catch (_) {
      _failed = true;
      _ready = false;
    }
    return _ready;
  }

  Future<void> load(String name, Float32List stereo) async {
    if (!_ready) return;
    try {
      final Uint8List wav = wavFromFloat(stereo);
      _sources[name] = await _soloud.loadMem('$name.${_seq++}.wav', wav);
    } catch (_) {}
  }

  bool has(String name) => _sources.containsKey(name);

  Future<void> play(
    String name, {
    double volume = 1.0,
    double pan = 0.0,
  }) async {
    if (!_ready || muted) return;
    final AudioSource? s = _sources[name];
    if (s == null) return;
    try {
      _soloud.play(s, volume: volume, pan: pan);
    } catch (_) {}
  }

  Future<void> loop(String name, {double volume = 1.0}) async {
    if (!_ready || muted) return;
    final AudioSource? s = _sources[name];
    if (s == null || _loops.containsKey(name)) return;
    try {
      final SoundHandle h = _soloud.play(s, volume: 0, looping: true);
      _soloud.fadeVolume(h, volume, fadeIn);
      _loops[name] = h;
      _loopLevel[name] = volume;
    } catch (_) {}
  }

  void setLoopVolume(String name, double v) {
    final SoundHandle? h = _loops[name];
    if (h == null || !_ready) return;
    try {
      _soloud.setVolume(h, v);
    } catch (_) {}
  }

  void stopLoops() {
    if (!_ready) return;
    for (final SoundHandle h in _loops.values) {
      try {
        _soloud.fadeVolume(h, 0, fadeOut);
        _soloud.scheduleStop(h, fadeOut);
      } catch (_) {}
    }
    _loops.clear();
    _loopLevel.clear();
    _held = false;
  }

  bool _held = false;

  bool get held => _held;

  void holdLoops(bool hold) {
    if (!_ready || _held == hold) return;
    _loops.forEach((String name, SoundHandle h) {
      try {
        if (hold) {
          _soloud.fadeVolume(h, 0, fadeOut);
          _soloud.schedulePause(h, fadeOut);
        } else {
          _soloud.setPause(h, false);
          _soloud.fadeVolume(h, _loopLevel[name] ?? 1.0, fadeBack);
        }
      } catch (_) {}
    });
    _held = hold;
  }

  bool get looping => _loops.isNotEmpty;

  int setVolume(int v) {
    _volume = v.clamp(volMin, volMax);
    if (_ready) {
      _soloud.setGlobalVolume(volumeCurve(_volume));
    }
    if (muted) stopLoops();
    return _volume;
  }

  void dispose() {
    stopLoops();
    if (_ready) {
      try {
        _soloud.deinit();
      } catch (_) {}
    }
    _ready = false;
  }
}
