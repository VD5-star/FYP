import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/audio.dart';
import '../core/ui.dart';
import 'dial.dart';
import 'draw.dart';
import 'logic.dart';
import 'session.dart';
import 'sounds.dart';

class SoundBundle {
  SoundBundle(this.buffers);

  final Map<String, Float32List> buffers;
}

const String mixName = 'mix';
const double mixPeak = 0.98;
const double mixMaster = 0.72;

SoundBundle buildSoundsJob(double seconds) {
  final Map<String, Float64List> raw = renderAllSounds(seconds: seconds);
  final int n = raw.values.first.length;
  final Float32List mix = Float32List(n * 2);
  raw.forEach((String name, Float64List mono) {
    final double pan = soundPans[name] ?? 0.0;
    final double lg = math.sqrt(0.5 * (1.0 - pan)) * 1.41;
    final double rg = math.sqrt(0.5 * (1.0 + pan)) * 1.41;
    for (int i = 0; i < n; i++) {
      mix[i * 2] += mono[i] * lg;
      mix[i * 2 + 1] += mono[i] * rg;
    }
  });
  double peak = 0;
  for (final double v in mix) {
    if (v.abs() > peak) peak = v.abs();
  }
  final double g = (peak > mixPeak ? mixPeak / peak : 1.0) * mixMaster;
  for (int i = 0; i < mix.length; i++) {
    mix[i] *= g;
  }
  return SoundBundle(<String, Float32List>{mixName: mix});
}

class AttendGame extends StatefulWidget {
  const AttendGame({super.key, this.seed, this.onExit, this.onDone, this.onReady});

  final int? seed;
  final VoidCallback? onExit;
  final ValueChanged<String>? onDone;
  final VoidCallback? onReady;

  @override
  State<AttendGame> createState() => _AttendGameState();
}

class _AttendGameState extends State<AttendGame>
    with SingleTickerProviderStateMixin {
  late final AttendLogic logic;
  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);
  final AudioEngine _audio = AudioEngine(smooth: true);
  Duration _last = Duration.zero;
  double _now = 0;
  bool _soundsReady = false;
  Session? _playing;

  @override
  void initState() {
    super.initState();
    logic = AttendLogic(seed: widget.seed);
    _ticker = createTicker(_tick)..start();
    _boot();
  }

  Future<void> _boot() async {
    unawaited(_loadSounds());
  }

  Future<void> _loadSounds() async {
    await _audio.init();
    final SoundBundle bundle = await Isolate.run(
      () => buildSoundsJob(loopSeconds),
    );
    for (final MapEntry<String, Float32List> e in bundle.buffers.entries) {
      await _audio.load(e.key, e.value);
    }
    _audio.setVolume(logic.volume);
    _soundsReady = true;
    widget.onReady?.call();
    if (mounted) setState(_maybeReady);
  }

  void _maybeReady() {
    logic.ready = _soundsReady;
  }

  void _tick(Duration elapsed) {
    final double dt = _last == Duration.zero
        ? 0.0
        : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _now = elapsed.inMicroseconds / 1e6;
    final String was = logic.page;
    logic.step(dt.clamp(0.0, 0.25), _now);
    if (logic.page != was) {
      if (logic.page == pageOver) widget.onDone?.call('listened to all five sounds');
      setState(() {});
    }
    _syncAudio();
    if (logic.quitting) {
      logic.quitting = false;
      widget.onExit?.call();
    }
    _frame.value++;
  }

  void _syncAudio() {
    if (!_audio.ready || !_soundsReady) return;
    if (_audio.volume != logic.volume) _audio.setVolume(logic.volume);
    if (!identical(_playing, logic.sess)) {
      _playing = logic.sess;
      _audio.stopLoops();
    }
    if (logic.soundShouldPlay) {
      if (_audio.held) {
        _audio.holdLoops(false);
      } else if (!_audio.looping) {
        unawaited(_audio.loop(mixName, volume: 1.0));
      }
    } else if (_audio.looping) {
      if (logic.paused && !logic.muted) {
        _audio.holdLoops(true);
      } else {
        _audio.stopLoops();
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    _audio.dispose();
    super.dispose();
  }

  Future<void> _pause() async {
    setState(logic.openPause);
    final String? key = await showActionSheet(
      context,
      attendLook,
      'paused',
      const <SheetAction>[
        SheetAction(
          'resume',
          'keep going',
          Icons.play_arrow_rounded,
          lead: true,
        ),
        SheetAction('again', 'start over', Icons.refresh_rounded),
        SheetAction('home', 'game menu', Icons.tune_rounded),
        SheetAction('quit', 'back to chat', Icons.forum_outlined),
      ],
    );
    if (!mounted) return;
    setState(() {
      if (key == 'again') {
        logic.begin();
      } else if (key == 'home') {
        logic.toMenu();
      } else if (key == 'quit') {
        logic.quit();
      } else {
        logic.closePause();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool running = logic.page == pageRun;
    return PopScope(
      canPop: logic.page == pageMenu,
      onPopInvokedWithResult: (bool did, Object? _) {
        if (did) return;
        if (running) {
          _pause();
        } else {
          setState(logic.toMenu);
        }
      },
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: CustomPaint(
              painter: AttendPainter(logic: logic, now: _now, repaint: _frame),
            ),
          ),
          if (logic.page == pageMenu) Positioned.fill(child: _menu()),
          if (logic.page == pageMenu)
            Positioned(
              top: 8,
              left: 12,
              child: RoundIcon(
                key: const Key('back-to-chat'),
                look: attendLook,
                icon: Icons.forum_outlined,
                onTap: () => widget.onExit?.call(),
              ),
            ),
          if (running)
            Positioned(
              top: 8,
              right: 12,
              child: RoundIcon(
                look: attendLook,
                icon: Icons.pause_rounded,
                onTap: _pause,
              ),
            ),
          if (logic.page == pageOver) Positioned.fill(child: _over()),
        ],
      ),
    );
  }

  Widget _menu() {
    final ShapeBand sh = logic.shape;
    final Widget title = Column(
      children: <Widget>[
        Text(
          'listen',
          style: TextStyle(
            color: attendLook.text,
            fontSize: 40,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'five sounds, one at a time',
          style: TextStyle(color: attendLook.dim, fontSize: 16),
        ),
      ],
    );
    final Widget dial = MinuteDial(
      look: attendLook,
      minutes: logic.minutes,
      onChanged: (double a) => setState(() => logic.setMinutesFromAngle(a)),
    );
    final Widget words = Column(
      children: <Widget>[
        Text(
          '${logic.minutes} minutes',
          style: TextStyle(
            color: attendLook.text,
            fontSize: 30,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          sh.name,
          style: TextStyle(
            color: attendLook.accent,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          sh.detail,
          textAlign: TextAlign.center,
          style: TextStyle(color: attendLook.faint, fontSize: 15),
        ),
      ],
    );
    final Widget begin = BigButton(
      look: attendLook,
      label: 'begin',
      busy: !logic.ready,
      onTap: () => setState(logic.begin),
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final bool wide = c.maxWidth > c.maxHeight;
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: Padding(
              padding: wide
                  ? const EdgeInsets.fromLTRB(32, 20, 32, 20)
                  : const EdgeInsets.fromLTRB(24, 40, 24, 24),
              child: wide
                  ? Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              title,
                              const SizedBox(height: 24),
                              dial,
                            ],
                          ),
                        ),
                        const SizedBox(width: 32),
                        Expanded(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 380),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                words,
                                const SizedBox(height: 28),
                                begin,
                              ],
                            ),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        title,
                        Column(
                          children: <Widget>[
                            const SizedBox(height: 32),
                            dial,
                            const SizedBox(height: 12),
                            words,
                            const SizedBox(height: 32),
                          ],
                        ),
                        begin,
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _over() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Material(
          color: attendLook.sheet,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'that is the end of it',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: attendLook.text,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'nothing was scored',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: attendLook.faint, fontSize: 15),
                ),
                const SizedBox(height: 24),
                BigButton(
                  look: attendLook,
                  label: 'again',
                  onTap: () => setState(logic.begin),
                ),
                const SizedBox(height: 10),
                BigButton(
                  look: attendLook,
                  label: 'game menu',
                  primary: false,
                  onTap: () => setState(logic.toMenu),
                ),
                const SizedBox(height: 10),
                BigButton(
                  look: attendLook,
                  label: 'back to chat',
                  primary: false,
                  onTap: () => widget.onExit?.call(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
