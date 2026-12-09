import 'package:flutter/material.dart';

import 'app.dart';
import 'logo.dart';
import 'motion.dart';
import 'palette.dart';
import 'parts.dart';
import 'vault.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.kago});

  final Kago kago;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String _pin = '';
  bool _wrong = false;
  bool _forgot = false;
  int _misses = 0;

  @override
  void initState() {
    super.initState();
    if (widget.kago.profile?.fingerprint ?? false) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _finger());
    }
  }

  Future<void> _finger() async {
    if (await Vault.fingerprint()) widget.kago.unlock();
  }

  Future<void> _press(String d) async {
    if (_pin.length >= 4) return;
    setState(() {
      _pin += d;
      _wrong = false;
    });
    if (_pin.length < 4) return;
    if (await Vault.checkPin(_pin)) {
      widget.kago.unlock();
      return;
    }
    if (!mounted) return;
    setState(() {
      _pin = '';
      _wrong = true;
      _misses++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    final bool finger = widget.kago.profile?.fingerprint ?? false;
    return Material(
      color: p.base,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: _forgot ? _erase(p) : _pad(p, finger),
          ),
        ),
      ),
    );
  }

  Widget _pad(Palette p, bool finger) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Logo(size: 72),
        const SizedBox(height: 12),
        const Heading('PsyBot is locked', size: 22),
        const SizedBox(height: 6),
        Body(
          _wrong ? 'That PIN is not right. Try again.' : 'Enter your PIN',
          faint: !_wrong,
        ),
        const SizedBox(height: 20),
        Shake(
          trigger: _misses,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              for (int i = 0; i < 4; i++)
                Container(
                  key: Key('pin-dot-$i'),
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < _pin.length ? p.green : Colors.transparent,
                    border: Border.all(color: p.green, width: 1.6),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        for (final List<String> row in const <List<String>>[
          <String>['1', '2', '3'],
          <String>['4', '5', '6'],
          <String>['7', '8', '9'],
          <String>['f', '0', '<'],
        ])
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[for (final String k in row) _key(p, k, finger)],
          ),
        const SizedBox(height: 12),
        TextButton(
          key: const Key('forgot-pin'),
          onPressed: () => setState(() => _forgot = true),
          child: Text('Forgot PIN?', style: TextStyle(color: p.faint)),
        ),
      ],
    );
  }

  Widget _key(Palette p, String k, bool finger) {
    Widget face;
    VoidCallback? tap;
    if (k == 'f') {
      if (!finger) return const SizedBox(width: 84, height: 72);
      face = Icon(Icons.fingerprint, color: p.green, size: 30);
      tap = _finger;
    } else if (k == '<') {
      face = Icon(Icons.backspace_outlined, color: p.dim, size: 24);
      tap = () => setState(() {
        if (_pin.isNotEmpty) _pin = _pin.substring(0, _pin.length - 1);
      });
    } else {
      face = Text(
        k,
        style: TextStyle(
          color: p.ink,
          fontSize: 26,
          fontWeight: FontWeight.w500,
        ),
      );
      tap = () => _press(k);
    }
    return SizedBox(
      width: 84,
      height: 72,
      child: InkWell(
        key: Key('pin-$k'),
        customBorder: const CircleBorder(),
        onTap: tap,
        child: Center(child: face),
      ),
    );
  }

  Widget _erase(Palette p) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Heading('Forgot your PIN?', size: 22),
          const SizedBox(height: 10),
          const Body(
            'To keep your chats private, the only way in without the PIN is to erase everything PsyBot has saved on this phone and start again.',
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              Pill(
                key: const Key('erase-all'),
                label: 'Erase and start again',
                danger: true,
                onTap: () async {
                  await Vault.clearPin();
                  widget.kago.wipe();
                },
              ),
              Pill(label: 'Back', onTap: () => setState(() => _forgot = false)),
            ],
          ),
        ],
      ),
    );
  }
}
