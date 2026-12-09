import 'dart:math' as math;

import 'package:flutter/material.dart';

class Rise extends StatelessWidget {
  const Rise({
    super.key,
    required this.child,
    this.delay = 0,
    this.from = 14,
    this.ms = 360,
  });

  final Widget child;
  final int delay;
  final double from;
  final int ms;

  @override
  Widget build(BuildContext context) {
    final int total = ms + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (BuildContext context, double t, Widget? c) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, (1 - t) * from), child: c),
      ),
    );
  }
}

class Pop extends StatelessWidget {
  const Pop({super.key, required this.child, this.delay = 0});

  final Widget child;
  final int delay;

  @override
  Widget build(BuildContext context) {
    final int total = 420 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutBack),
      child: child,
      builder: (BuildContext context, double t, Widget? c) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.scale(scale: 0.6 + 0.4 * t, child: c),
      ),
    );
  }
}

class Shake extends StatefulWidget {
  const Shake({super.key, required this.child, required this.trigger});

  final Widget child;
  final int trigger;

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (BuildContext context, Widget? c) {
      final double t = _c.value;
      final double dx = math.sin(t * math.pi * 6) * (1 - t) * 12;
      return Transform.translate(offset: Offset(dx, 0), child: c);
    },
  );
}
