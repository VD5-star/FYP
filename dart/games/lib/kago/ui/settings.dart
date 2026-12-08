import 'package:flutter/material.dart';

import '../core/data.dart';
import 'app.dart';
import 'device.dart';
import 'face.dart';
import 'nudge.dart';
import 'palette.dart';
import 'parts.dart';
import 'vault.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.kago, required this.onWiped});

  final Kago kago;
  final void Function({bool saved}) onWiped;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final Profile _p = widget.kago.profile!;
  late final TextEditingController _nick = TextEditingController(text: _p.nickname);
  late final TextEditingController _name = TextEditingController(text: _p.name);
  late final TextEditingController _age = TextEditingController(text: '${_p.age}');
  late final TextEditingController _server = TextEditingController(text: _p.server);
  late final TextEditingController _model = TextEditingController(text: _p.model);
  String? _check;

  @override
  void dispose() {
    _nick.dispose();
    _name.dispose();
    _age.dispose();
    _server.dispose();
    _model.dispose();
    super.dispose();
  }

  void _say(String s) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(s)));

  void _saveAbout() {
    final int? age = int.tryParse(_age.text.trim());
    if (_nick.text.trim().isEmpty || age == null || age < 18 || age > 119) {
      _say('Add a nickname and an age of 18 or over.');
      return;
    }
    _p
      ..nickname = _nick.text.trim()
      ..name = _name.text.trim()
      ..age = age;
    widget.kago.saveProfile();
    _say('Saved.');
  }

  Future<void> _testServer() async {
    _p
      ..server = _server.text.trim()
      ..model = _model.text.trim();
    widget.kago.saveProfile();
    setState(() => _check = 'Checking...');
    final bool ok = await widget.kago.brain!.llm.alive();
    if (mounted) {
      setState(() => _check = ok ? 'Connected.' : 'Not reachable, or the model is missing.');
    }
  }

  Future<String?> _askPin() async {
    final TextEditingController a = TextEditingController();
    final TextEditingController b = TextEditingController();
    final String? pin = await showDialog<String>(
      context: context,
      builder: (BuildContext c) => AlertDialog(
        title: const Text('Choose a 4-digit PIN'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              key: const Key('pin-new'),
              controller: a,
              obscureText: true,
              maxLength: 4,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'PIN'),
            ),
            TextField(
              key: const Key('pin-again'),
              controller: b,
              obscureText: true,
              maxLength: 4,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'PIN again'),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          TextButton(
            key: const Key('pin-save'),
            onPressed: () => Navigator.pop(c, a.text == b.text ? a.text : ''),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    a.dispose();
    b.dispose();
    if (pin == null) return null;
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      _say('The two PINs must match and be 4 digits.');
      return null;
    }
    return pin;
  }

  Future<void> _lock(bool on) async {
    if (on) {
      final String? pin = await _askPin();
      if (pin == null) return;
      await Vault.setPin(pin);
    } else {
      await Vault.clearPin();
      _p.fingerprint = false;
    }
    _p.lock = on;
    widget.kago.saveProfile();
    if (mounted) setState(() {});
  }

  Future<void> _finger(bool on) async {
    if (on) {
      if (!await Vault.canFingerprint()) {
        _say('This phone has no fingerprint set up.');
        return;
      }
      if (!await Vault.fingerprint()) return;
    }
    _p.fingerprint = on;
    widget.kago.saveProfile();
    if (mounted) setState(() {});
  }

  Future<void> _remind(bool on) async {
    int at = -1;
    if (on) {
      final TimeOfDay? t = await showTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 20, minute: 0),
      );
      if (t == null) return;
      if (!await Nudge.ask()) {
        _say('Allow notifications for PsyBot in the phone settings first.');
        return;
      }
      at = t.hour * 60 + t.minute;
    }
    _p.remindAt = at;
    widget.kago.saveProfile();
    if (mounted) setState(() {});
  }

  String _clock(int m) => TimeOfDay(hour: m ~/ 60, minute: m % 60).format(context);

  Future<void> _textConsent(bool on) async {
    if (on && widget.kago.store.contacts().isEmpty) {
      _say('Add an emergency contact first.');
      return;
    }
    if (on && !await Device.askText()) {
      _say('Without the SMS permission the emergency text cannot be sent.');
    }
    _p.textConsent = on;
    widget.kago.saveProfile();
    setState(() {});
  }

  Future<void> _wipeMenu() async {
    final Palette p = Hue.of(context);
    final String? pick = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: p.panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext c) => Hue(
        palette: p,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Heading('Delete data', size: 20),
                const SizedBox(height: 8),
                Line(
                  key: const Key('wipe-chats'),
                  title: 'All saved chats',
                  detail: 'every saved chat on this phone',
                  icon: Icons.chat_bubble_outline,
                  danger: true,
                  onTap: () => Navigator.of(c).pop('chats'),
                ),
                Line(
                  key: const Key('wipe-learned'),
                  title: 'What Kago knows about me',
                  detail: 'what Kago learned from your chats, and the research scores',
                  icon: Icons.psychology_alt_outlined,
                  danger: true,
                  onTap: () => Navigator.of(c).pop('learned'),
                ),
                Line(
                  key: const Key('wipe-all'),
                  title: 'Everything',
                  detail: 'profile, contacts, chats and all data; back to the start',
                  icon: Icons.restart_alt,
                  danger: true,
                  onTap: () => Navigator.of(c).pop('all'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || pick == null) return;
    switch (pick) {
      case 'chats':
        if (!await confirm(context, 'Delete all chats?', 'Every saved chat will be removed from this phone.')) {
          return;
        }
        widget.kago.brain?.session.saved = false;
        widget.kago.store.deleteSessions();
        widget.onWiped();
        _say('All chats deleted.');
      case 'learned':
        if (!await confirm(context, 'Forget everything learned?', 'Kago will start knowing nothing about you. Your chats stay unless you delete them.', yes: 'Forget')) {
          return;
        }
        widget.kago.brain?.forget();
        setState(() {});
        _say('Kago has forgotten what it learned about you.');
      case 'all':
        if (!await confirm(context, 'Delete everything?', 'This removes all PsyBot data from this phone. It cannot be undone.')) {
          return;
        }
        if (!mounted) return;
        Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
        widget.kago.wipe();
    }
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    final int scores = widget.kago.store.scores().length;
    return Screen(
      title: 'Settings',
      children: <Widget>[
        const Label('Look'),
        Wrap(
          spacing: 8,
          children: <Widget>[
            Pill(
              key: const Key('theme-dark'),
              label: 'Dark',
              icon: Icons.dark_mode_outlined,
              selected: _p.dark,
              onTap: () {
                _p.dark = true;
                widget.kago.saveProfile();
              },
            ),
            Pill(
              key: const Key('theme-light'),
              label: 'Light',
              icon: Icons.light_mode_outlined,
              selected: !_p.dark,
              onTap: () {
                _p.dark = false;
                widget.kago.saveProfile();
              },
            ),
          ],
        ),
        const Label('About you'),
        TextField(
          controller: _nick,
          decoration: const InputDecoration(labelText: 'Nickname'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'First name (optional)'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _age,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Age'),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: Pill(label: 'Save', strong: true, onTap: _saveAbout),
        ),
        const Label('Safety and research'),
        SwitchListTile(
          value: _p.textConsent,
          contentPadding: EdgeInsets.zero,
          onChanged: _textConsent,
          title: const Body('Emergency text'),
          subtitle: const Body(
            'In an extreme emergency only, text your first contact without asking.',
            faint: true,
            size: 14,
          ),
        ),
        SwitchListTile(
          value: _p.researchConsent,
          contentPadding: EdgeInsets.zero,
          onChanged: (bool v) {
            _p.researchConsent = v;
            widget.kago.saveProfile();
            setState(() {});
          },
          title: const Body('Help the research'),
          subtitle: Body(
            'Anonymous mood scores, no names or messages. Stored now: $scores.',
            faint: true,
            size: 14,
          ),
        ),
        SwitchListTile(
          key: const Key('camera'),
          value: _p.camera,
          contentPadding: EdgeInsets.zero,
          onChanged: (bool v) async {
            _p.camera = v;
            widget.kago.saveProfile();
            if (!v) {
              await FaceWatch.instance.stop();
              FaceWatch.instance.reader.clear();
            }
            setState(() {});
          },
          title: const Body('Mood camera'),
          subtitle: const Body(
            'Let Kago read your mood from the front camera while you talk. Nothing is saved or sent.',
            faint: true,
            size: 14,
          ),
        ),
        SwitchListTile(
          key: const Key('crash-reports'),
          value: _p.crashReports,
          contentPadding: EdgeInsets.zero,
          onChanged: (bool v) {
            _p.crashReports = v;
            widget.kago.saveProfile();
            setState(() {});
          },
          title: const Body('Send crash reports'),
          subtitle: const Body(
            'When the app breaks, send a technical error report. Never your messages.',
            faint: true,
            size: 14,
          ),
        ),
        const Label('Privacy and reminders'),
        SwitchListTile(
          key: const Key('app-lock'),
          value: _p.lock,
          contentPadding: EdgeInsets.zero,
          onChanged: _lock,
          title: const Body('App lock'),
          subtitle: const Body(
            'Ask for a PIN when PsyBot opens or comes back after half a minute.',
            faint: true,
            size: 14,
          ),
        ),
        if (_p.lock)
          SwitchListTile(
            key: const Key('fingerprint'),
            value: _p.fingerprint,
            contentPadding: EdgeInsets.zero,
            onChanged: _finger,
            title: const Body('Unlock with fingerprint'),
            subtitle: const Body('Optional. The PIN always works too.', faint: true, size: 14),
          ),
        SwitchListTile(
          key: const Key('daily-reminder'),
          value: _p.remindAt >= 0,
          contentPadding: EdgeInsets.zero,
          onChanged: _remind,
          title: const Body('Daily check-in'),
          subtitle: Body(
            _p.remindAt >= 0
                ? 'A gentle note from Kago every day at ${_clock(_p.remindAt)}.'
                : 'A gentle note from Kago once a day, at a time you choose.',
            faint: true,
            size: 14,
          ),
        ),
        const Label('Your data'),
        Line(
          key: const Key('wipe'),
          title: 'Delete data',
          detail: 'chats, what Kago learned, or everything',
          icon: Icons.delete_outline,
          danger: true,
          onTap: _wipeMenu,
        ),
        const Label('Model server'),
        const Body(
          'Where Kago thinks. On the emulator the laptop is 10.0.2.2.',
          faint: true,
          size: 14,
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _server,
          decoration: const InputDecoration(labelText: 'Server address'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _model,
          decoration: const InputDecoration(labelText: 'Model'),
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Pill(label: 'Save and test', onTap: _testServer),
            const SizedBox(width: 12),
            if (_check != null)
              Expanded(child: Text(_check!, style: TextStyle(color: p.dim))),
          ],
        ),
      ],
    );
  }
}
