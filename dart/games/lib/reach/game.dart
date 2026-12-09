import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/ui.dart';
import 'audio.dart';
import 'draw.dart';
import 'engine.dart';
import 'logic.dart';
import 'mlkit_pose.dart';
import 'pose_source.dart';
import 'targets.dart';
import 'view.dart';

const String desktopNote =
    'body tracking needs a phone, this screen has no camera';

class ReachGame extends StatefulWidget {
  const ReachGame({
    super.key,
    this.seed,
    this.sound = true,
    this.poseSource,
    this.onClose,
    this.onDone,
    this.onReady,
  });

  final int? seed;
  final bool sound;
  final PoseSource? poseSource;
  final VoidCallback? onClose;
  final ValueChanged<String>? onDone;
  final VoidCallback? onReady;

  @override
  State<ReachGame> createState() => ReachGameState();
}

class ReachGameState extends State<ReachGame>
    with SingleTickerProviderStateMixin {
  late final ReachLogic logic;
  late final PoseSource pose;
  late final Ticker _ticker;
  final ValueNotifier<int> _tick = ValueNotifier<int>(0);

  ReachAudio? audio;
  bool _cameraOn = false;

  @override
  void initState() {
    super.initState();
    pose = widget.poseSource ?? createPoseSource();
    logic = ReachLogic(seed: widget.seed);
    logic.trackingNote = pose.supported ? '' : desktopNote;
    logic.onHitSound = _playHit;
    logic.onDoneSound = () => audio?.done();
    logic.onClose = () => widget.onClose?.call();
    logic.onPickCamera = _pickCamera;
    _ticker = createTicker(_frame)..start();
    if (widget.sound) _initAudio();
    _startPose();
  }

  void _playHit(Hit hit) {
    final ReachAudio? a = audio;
    if (a == null) return;
    if (hit.bonus) {
      a.reward();
    } else {
      a.hit();
    }
  }

  Future<void> _initAudio() async {
    final ReachAudio a = ReachAudio(seed: widget.seed ?? 0);
    await a.load();
    a.setVolume(logic.volume);
    if (!mounted) {
      a.dispose();
      return;
    }
    setState(() => audio = a);
  }

  Future<void> _startPose() async {
    if (!pose.supported) {
      widget.onReady?.call();
      return;
    }
    final bool ok = await pose.start();
    widget.onReady?.call();
    if (!mounted) return;
    setState(() {
      _cameraOn = ok;
      if (!ok) logic.trackingNote = pose.status;
      logic.setCameras(pose.cameras, pose.cameraIndex);
    });
  }

  Future<bool> _pickCamera(int index) async {
    setState(() => _cameraOn = false);
    final bool ok = await pose.useCamera(index);
    if (!mounted) return ok;
    setState(() {
      _cameraOn = ok;
      if (!ok) logic.trackingNote = pose.status;
    });
    return ok;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _tick.dispose();
    audio?.dispose();
    if (widget.poseSource == null) pose.dispose();
    super.dispose();
  }

  void _frame(Duration d) {
    final double now = d.inMicroseconds / 1000000.0;
    final String before = logic.engine.state.phase;
    final bool wasTracking = logic.tracking;
    logic.step(pose.latest, now);
    if (logic.engine.state.phase != before && logic.engine.state.phase == finished) {
      final Summary s = logic.summary();
      widget.onDone?.call('touched ${s.hits} targets');
    }
    if (logic.engine.state.phase != before || logic.tracking != wasTracking) {
      setState(() {});
    }
    _tick.value = _tick.value + 1;
  }

  Future<void> _pause() async {
    setState(logic.pause);
    final String? key = await showActionSheet(
      context,
      reachLook,
      'paused',
      const <SheetAction>[
        SheetAction(
          'resume',
          'keep going',
          Icons.play_arrow_rounded,
          lead: true,
        ),
        SheetAction('finish', 'finish now', Icons.flag_rounded),
        SheetAction('home', 'game menu', Icons.tune_rounded),
        SheetAction('quit', 'back to chat', Icons.forum_outlined),
      ],
    );
    if (!mounted) return;
    setState(() {
      if (key == 'finish') {
        logic.finish();
      } else if (key == 'home') {
        logic.toMenu();
      } else if (key == 'quit') {
        logic.close();
      } else {
        logic.resume();
      }
    });
  }

  void _onBack() {
    if (logic.showSummary) {
      setState(logic.toMenu);
    } else if (logic.page == pagePlay && !logic.showPause) {
      _pause();
    }
  }

  Widget _camera() {
    final PoseSource p = pose;
    if (!_cameraOn || p is! MlKitPoseSource) return const SizedBox.shrink();
    final CameraController? c = p.controller;
    final List<double>? up = p.previewSize;
    if (c == null || up == null || !c.value.isInitialized) {
      return const SizedBox.shrink();
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: FittedBox(
        fit: BoxFit.fill,
        child: SizedBox(
          width: up[0],
          height: up[1],
          child: p.previewMirrored == p.mirroring
              ? CameraPreview(c)
              : Transform.flip(flipX: true, child: CameraPreview(c)),
        ),
      ),
    );
  }

  Widget _cameraLayer(BoxConstraints c) {
    final PoseSource p = pose;
    final List<double>? up = p is MlKitPoseSource ? p.previewSize : null;
    if (up == null) return const SizedBox.shrink();
    final ViewMap v = logic.mapFor(up[0], up[1]);
    return Positioned(
      left: v.left,
      top: v.upper,
      width: v.playW,
      height: v.playH,
      child: _camera(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: logic.inMenu,
      onPopInvokedWithResult: (bool did, Object? _) {
        if (!did) _onBack();
      },
      child: Backdrop(
        look: reachLook,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints c) {
            logic.resize(c.maxWidth, c.maxHeight);
            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                _cameraLayer(c),
                Positioned.fill(
                  child: CustomPaint(
                    painter: ReachPainter(logic: logic, repaint: _tick),
                  ),
                ),
                if (logic.inMenu) Positioned.fill(child: _menu()),
                if (logic.page == pagePlay && !logic.showSummary) ..._play(),
                if (logic.showSummary) Positioned.fill(child: _summary()),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _play() {
    return <Widget>[
      Positioned(
        top: 12,
        right: logic.wide ? (sideWidth - 52) / 2 : 12,
        child: RoundIcon(
          look: reachLook,
          icon: Icons.pause_rounded,
          onTap: _pause,
        ),
      ),
      if (!logic.tracking)
        Positioned(
          left: 24,
          right: logic.right + 24,
          bottom: logic.wide ? 24 : 40,
          child: _note(
            logic.trackingNote.isEmpty
                ? 'step back so the camera can see all of you'
                : logic.trackingNote,
          ),
        ),
    ];
  }

  Widget _note(String text) {
    return Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xAA000000),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: reachLook.text, fontSize: 15),
          ),
        ),
      ),
    );
  }

  Widget _menu() {
    final bool seen = logic.tracking;
    final String status = logic.trackingNote.isNotEmpty
        ? logic.trackingNote
        : seen
        ? 'I can see you, you are ready'
        : 'stand back so your whole body fits';
    final Widget head = DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xCC000000), Color(0x00000000)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 14, 28),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'move',
                    style: TextStyle(
                      color: reachLook.text,
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _status(status, seen),
                ],
              ),
            ),
            RoundIcon(
              key: const Key('back-to-chat'),
              look: reachLook,
              icon: Icons.forum_outlined,
              onTap: logic.close,
            ),
            if (logic.hasCameraChoice) const SizedBox(width: 8),
            if (logic.hasCameraChoice)
              RoundIcon(
                look: reachLook,
                icon: Icons.cameraswitch_outlined,
                onTap: () async {
                  await logic.cycleCamera();
                  if (mounted) setState(() {});
                },
              ),
          ],
        ),
      ),
    );
    if (logic.wide) {
      return Row(
        children: <Widget>[
          Expanded(child: Column(children: <Widget>[head, const Spacer()])),
          SizedBox(
            width: (logic.w * 0.46).clamp(320.0, 460.0),
            child: _panel(),
          ),
        ],
      );
    }
    return Column(
      children: <Widget>[
        head,
        Expanded(
          child: Align(alignment: Alignment.bottomCenter, child: _panel()),
        ),
      ],
    );
  }

  Widget _status(String text, bool seen) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0x99000000),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: seen ? reachLook.accent : bandColors[far],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text,
                style: TextStyle(color: reachLook.text, fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _panel() {
    final bool wide = logic.wide;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: reachLook.sheet.withValues(alpha: 0.94),
        borderRadius: wide
            ? const BorderRadius.horizontal(left: Radius.circular(28))
            : const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Center(
        heightFactor: wide ? null : 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _modeSwitch(),
                const SizedBox(height: 20),
                SizedBox(
                  height: 116,
                  child: logic.mode == timed ? _minutes() : _noClock(),
                ),
                const SizedBox(height: 16),
                BigButton(
                  look: reachLook,
                  label: 'begin',
                  onTap: () => setState(logic.begin),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _minutes() {
    final List<String> words = logic.shapeWords;
    final int m = logic.minutes;
    return Column(
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Text(
              '$m',
              style: TextStyle(
                color: reachLook.text,
                fontSize: 40,
                height: 1.0,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              m == 1 ? 'minute' : 'minutes',
              style: TextStyle(color: reachLook.dim, fontSize: 16),
            ),
            const Spacer(),
            Text(
              words[0],
              style: TextStyle(
                color: reachLook.accent,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderThemeData(
            trackHeight: 6,
            activeTrackColor: reachLook.accent,
            inactiveTrackColor: reachLook.line,
            thumbColor: reachLook.accent,
            overlayColor: reachLook.accent.withValues(alpha: 0.18),
            activeTickMarkColor: reachLook.onAccent,
            inactiveTickMarkColor: reachLook.faint,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 13),
          ),
          child: Slider(
            value: m.toDouble(),
            min: minMinutes.toDouble(),
            max: maxMinutes.toDouble(),
            divisions: maxMinutes - minMinutes,
            onChanged: (double v) =>
                setState(() => logic.setMinutes(v.round())),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            words[1],
            style: TextStyle(color: reachLook.faint, fontSize: 14),
          ),
        ),
      ],
    );
  }

  Widget _noClock() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Text(
          'no clock',
          style: TextStyle(
            color: reachLook.text,
            fontSize: 24,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'stop whenever you want',
          style: TextStyle(color: reachLook.faint, fontSize: 14),
        ),
      ],
    );
  }

  Widget _modeSwitch() {
    Widget side(String key, String label, IconData icon) {
      final bool on = logic.mode == key;
      final Color ink = on ? reachLook.onAccent : reachLook.dim;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => setState(() => logic.setMode(key)),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 48,
            decoration: BoxDecoration(
              color: on ? reachLook.accent : const Color(0x00000000),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(icon, size: 20, color: ink),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    color: ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: reachLook.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: reachLook.line),
      ),
      child: Row(
        children: <Widget>[
          side(timed, 'timed', Icons.timer_outlined),
          side(calm, 'calm', Icons.self_improvement_rounded),
        ],
      ),
    );
  }

  Widget _summary() {
    final List<List<String>> stats = summaryStats(logic.summary(), logic.mode);
    final String bands = bandBreakdown(logic.summary());
    return ColoredBox(
      color: const Color(0x99000000),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: logic.wide ? 640 : 460),
            child: Material(
              color: reachLook.sheet,
              borderRadius: BorderRadius.circular(24),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      'well done',
                      style: TextStyle(
                        color: reachLook.text,
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'nothing is saved, nothing is ranked',
                      style: TextStyle(color: reachLook.faint, fontSize: 14),
                    ),
                    const SizedBox(height: 22),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 26,
                      runSpacing: 14,
                      children: <Widget>[
                        for (final List<String> s in stats)
                          Column(
                            children: <Widget>[
                              Text(
                                s[1],
                                style: TextStyle(
                                  color: reachLook.text,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                s[0],
                                style: TextStyle(
                                  color: reachLook.faint,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    if (bands.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 14),
                      Text(
                        bands,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: reachLook.dim, fontSize: 14),
                      ),
                    ],
                    const SizedBox(height: 24),
                    _endButtons(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _endButtons() {
    final List<Widget> buttons = <Widget>[
      BigButton(
        look: reachLook,
        label: 'again',
        onTap: () => setState(logic.begin),
      ),
      BigButton(
        look: reachLook,
        label: 'game menu',
        primary: false,
        onTap: () => setState(logic.toMenu),
      ),
      BigButton(
        look: reachLook,
        label: 'back to chat',
        primary: false,
        onTap: logic.close,
      ),
    ];
    if (logic.wide) {
      return Row(
        children: <Widget>[
          for (int i = 0; i < buttons.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: buttons[i]),
          ],
        ],
      );
    }
    return Column(
      children: <Widget>[
        for (int i = 0; i < buttons.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: 10),
          buttons[i],
        ],
      ],
    );
  }
}
