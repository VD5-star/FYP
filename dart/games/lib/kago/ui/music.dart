import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';


class Player extends ChangeNotifier {
  Player._();

  static final Player instance = Player._();

  final SoLoud _s = SoLoud.instance;
  AudioSource? _own;
  SoundHandle? _handle;
  String? playing;
  double volume = 0.6;
  bool loading = false;

  Future<bool> _ready() async {
    if (_s.isInitialized) return true;
    try {
      await _s.init();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> play(String path) async {
    if (loading) return;
    loading = true;
    notifyListeners();
    try {
      await stop(notify: false);
      if (!await _ready()) return;
      if (_own != null) await _s.disposeSource(_own!);
      _own = await _s.loadFile(path, mode: LoadMode.disk);
      final AudioSource src = _own!;
      _handle = _s.play(src, looping: true, volume: 0);
      _s.fadeVolume(_handle!, volume, const Duration(milliseconds: 1500));
      playing = path;
    } catch (_) {
      playing = null;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> stop({bool notify = true}) async {
    final SoundHandle? h = _handle;
    _handle = null;
    playing = null;
    if (h != null && _s.isInitialized) {
      try {
        await _s.stop(h);
      } catch (_) {}
    }
    if (notify) notifyListeners();
  }

  void setVolume(double v) {
    volume = v;
    final SoundHandle? h = _handle;
    if (h != null && _s.isInitialized) _s.setVolume(h, v);
    notifyListeners();
  }

  Future<void> release() async {
    await stop();
    final AudioSource? own = _own;
    _own = null;
    if (own != null && _s.isInitialized) {
      try {
        await _s.disposeSource(own);
      } catch (_) {}
    }
  }
}
