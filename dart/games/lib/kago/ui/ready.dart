import 'package:flutter/material.dart';

import '../core/local.dart';
import 'logo.dart';
import 'motion.dart';
import 'palette.dart';
import 'parts.dart';
import 'report.dart';

class GettingReady extends StatefulWidget {
  const GettingReady({
    super.key,
    required this.weights,
    required this.onDone,
    this.mind,
  });

  final Weights weights;
  final VoidCallback onDone;
  final Mind? mind;

  @override
  State<GettingReady> createState() => _GettingReadyState();
}

class _GettingReadyState extends State<GettingReady> {
  Mind get _mind => widget.mind ?? Mind.instance;

  bool _busy = false;
  bool _failed = false;
  bool _loading = false;
  int _got = 0;
  int _total = 0;

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _failed = false;
      _loading = false;
      _got = 0;
      _total = widget.weights.bytes;
    });
    try {
      await _mind.load(
        widget.weights,
        onProgress: (int got, int total) {
          if (!mounted) return;
          setState(() {
            _got = got;
            _total = total > 0 ? total : widget.weights.bytes;
            _loading = got >= _total;
          });
        },
      );
      if (!mounted) return;
      widget.onDone();
    } catch (e, st) {
      Report.error(e, st, where: 'model download');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  String _mb(int bytes) => '${(bytes / 1000000).round()} MB';

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    final double? share = _total > 0 && !_loading
        ? (_got / _total).clamp(0.0, 1.0)
        : null;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Spacer(),
              const Center(child: Logo(size: 120)),
              const SizedBox(height: 28),
              const Rise(child: Heading('Getting Kago ready')),
              const SizedBox(height: 12),
              Rise(
                delay: 80,
                child: Body(
                  'Kago thinks right here on your phone, so nothing you write ever '
                  'leaves it. To do that, Kago needs a one-time download of '
                  '${widget.weights.megabytes} MB. After that, chatting works '
                  'without the internet.',
                ),
              ),
              const SizedBox(height: 10),
              const Rise(
                delay: 140,
                child: Body(
                  'Wi-Fi is best for this step.',
                  faint: true,
                  size: 14,
                ),
              ),
              const SizedBox(height: 28),
              if (_busy) ...<Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    key: const Key('model-progress'),
                    value: share,
                    minHeight: 8,
                    color: p.green,
                    backgroundColor: p.line,
                  ),
                ),
                const SizedBox(height: 10),
                Body(
                  _loading
                      ? 'Almost there. Waking Kago up...'
                      : '${_mb(_got)} of ${_mb(_total)}',
                  faint: true,
                  size: 14,
                ),
                const SizedBox(height: 6),
                const Body(
                  'You can keep the app open in the background. If the download '
                  'stops, it carries on from where it left off.',
                  faint: true,
                  size: 13,
                ),
              ] else ...<Widget>[
                if (_failed) ...<Widget>[
                  const Body(
                    'The download did not finish. Check your connection and try again.',
                    size: 15,
                  ),
                  const SizedBox(height: 14),
                ],
                Pop(
                  child: Pill(
                    key: const Key('model-start'),
                    label: _failed ? 'Try again' : 'Download Kago',
                    icon: _failed ? Icons.refresh : Icons.download_rounded,
                    strong: true,
                    wide: true,
                    onTap: _start,
                  ),
                ),
              ],
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}
