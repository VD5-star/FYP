import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/shell.dart';

import '../core/local.dart';
import '../core/brain.dart';
import '../core/data.dart';
import '../core/safety.dart';
import 'app.dart';
import 'device.dart';
import 'face.dart';
import 'games.dart';
import 'home.dart';
import 'logo.dart';
import 'motion.dart';
import 'palette.dart';
import 'nudge.dart';
import 'parts.dart';
import 'report.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.kago});

  final Kago kago;

  @override
  State<ChatScreen> createState() => ChatScreenState();
}

class ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  bool _busy = false;
  bool _waiting = false;
  String? _error;
  Alarm _alarm = Alarm.none;
  bool _alarmShown = false;
  String? _texted;
  bool _textedThisChat = false;
  int _run = 0;

  Brain get _brain => widget.kago.brain!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_brain.session.messages.isEmpty) _brain.start();
    unawaited(FaceWatch.instance.start());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(FaceWatch.instance.stop());
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      widget.kago.brain?.close();
      unawaited(FaceWatch.instance.stop());
    } else if (state == AppLifecycleState.resumed &&
        TickerMode.valuesOf(context).enabled) {
      unawaited(FaceWatch.instance.start());
    }
  }

  void _drop() {
    if (!_busy) return;
    _run++;
    Mind.instance.stop();
    _busy = false;
    _waiting = false;
  }

  void _reset() {
    _input.clear();
    _error = null;
    _alarm = Alarm.none;
    _alarmShown = false;
    _texted = null;
    _textedThisChat = false;
  }

  void newChat({bool saved = true}) {
    _drop();
    setState(() {
      _brain.start(saved: saved);
      _reset();
    });
  }

  void open(Session s) {
    _drop();
    setState(() {
      _brain.resume(s);
      _reset();
    });
  }

  void _keep(bool saved) {
    setState(() => _brain.keep(saved));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(
            saved
                ? 'This chat will be saved and Kago will remember it.'
                : 'Passing chat: it will be gone when you leave it.',
          ),
        ),
      );
  }

  Future<void> _send() async {
    final String text = _input.text.trim();
    if (text.isEmpty || _busy) return;
    _input.clear();
    final int run = ++_run;
    setState(() {
      _busy = true;
      _waiting = true;
      _error = null;
    });
    _brain.face = FaceWatch.instance.note;
    final Alarm early = _brain.earlyFor(text);
    if (early.sendText) unawaited(_emergencyText());
    if (early.level >= 2) _raise(early);
    try {
      await for (final String _ in _brain.send(text)) {
        if (!mounted || run != _run) return;
        setState(() => _waiting = false);
      }
    } catch (e, st) {
      if (!mounted || run != _run) return;
      Report.error(e, st, where: 'chat');
      setState(
        () => _error = 'Kago could not answer just now. Please try again.',
      );
      if (_brain.llm is OnDevice &&
          !await Mind.instance.stored(widget.kago.weights)) {
        widget.kago.modelMissing();
      }
      _input.text = text;
      final List<Message> m = _brain.session.messages;
      if (m.isNotEmpty && m.last.user) m.removeLast();
    }
    if (!mounted || run != _run) return;
    setState(() {
      _busy = false;
      _waiting = false;
    });
    if (_error != null || !_brain.shouldRead) return;
    final Alarm a = await _brain.read();
    if (!mounted || run != _run) return;
    if (a.sendText) unawaited(_emergencyText());
    _raise(a);
  }

  Future<void> _play(String title) async {
    if (_busy) return;
    final GameEntry e = gameEntries.firstWhere(
      (GameEntry g) => g.title == title,
    );
    played(await openGame(context, e));
  }

  void played(GameRun run) {
    if (!mounted) return;
    setState(
      () => _brain.played(
        Play(
          game: run.title,
          seconds: run.seconds,
          finished: run.finished,
          detail: run.detail,
        ),
      ),
    );
  }

  void _raise(Alarm a) {
    final bool person = _brain.session.reading.personProblem;
    final bool show = a.level >= 2 || (a.level == 1 && !person);
    if (!show) return;
    if (a.level <= _alarm.level && _alarmShown) return;
    if (a.level >= 2 && _alarm.level < 2) Nudge.checkIn();
    setState(() {
      _alarm = a;
      _alarmShown = true;
    });
  }

  Future<void> _emergencyText() async {
    if (_textedThisChat) return;
    _textedThisChat = true;
    final Profile p = widget.kago.profile!;
    final Contact? c = textTarget(_brain.contacts);
    if (c == null) return;
    final bool ok = await Device.text(c.phone, alertText(p));
    if (mounted && ok) setState(() => _texted = c.name);
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    final Session s = _brain.session;
    final bool fresh = !s.messages.any((Message m) => m.user);
    final List<Widget> items = <Widget>[
      for (final Message m in s.messages)
        if (m.text.isNotEmpty)
          Rise(
            key: ObjectKey(m),
            child: _Bubble(message: m),
          ),
      if (!_busy && _brain.suggested != null)
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 14, top: 2, bottom: 6),
            child: Pop(
              delay: 150,
              child: Pill(
                key: const Key('play-suggested'),
                label: 'Play ${_brain.suggested}',
                icon: Icons.sports_esports_outlined,
                onTap: () => _play(_brain.suggested!),
              ),
            ),
          ),
        ),
      if (_waiting) const _Typing(),
      if (_texted != null)
        _Note(
          icon: Icons.sms_outlined,
          text: 'An emergency text was sent to $_texted. You are not alone.',
        ),
      if (_alarmShown && _alarm.level > 0)
        _CallCard(
          level: _alarm.level,
          contacts: contactsFor(_brain.contacts, s.reading, _alarm.level),
          message: reachText(_brain.profile),
          onDismiss: () => setState(() => _alarmShown = false),
        ),
      if (_error != null)
        _Note(icon: Icons.cloud_off, text: _error!, danger: true),
    ];
    return Scaffold(
      drawer: Drawer(
        backgroundColor: Hue.of(context).base,
        child: Builder(
          builder: (BuildContext c) => ChatsSheet(
            key: ValueKey<String>(s.id),
            kago: widget.kago,
            side: true,
            onNew: (bool saved) {
              Navigator.of(c).pop();
              newChat(saved: saved);
            },
            onOpen: (Session x) {
              Navigator.of(c).pop();
              open(x);
            },
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              child: Row(
                children: <Widget>[
                  Builder(
                    builder: (BuildContext c) => Glyph(
                      key: const Key('chats-menu'),
                      icon: Icons.menu,
                      tip: 'Your chats',
                      onTap: () => Scaffold.of(c).openDrawer(),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Logo(size: 30),
                  const SizedBox(width: 8),
                  const Heading('Kago', size: 22, green: true),
                  const SizedBox(width: 10),
                  _KindSwitch(saved: s.saved, onChanged: _keep),
                  const Spacer(),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView(
                    controller: _scroll,
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    children: items.reversed.toList(),
                  ),
                ),
              ),
            ),
            if (fresh)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: <Widget>[
                    Pill(
                      key: const Key('kind-saved'),
                      label: 'Saved chat',
                      icon: Icons.bookmark_border,
                      selected: s.saved,
                      onTap: () => _keep(true),
                    ),
                    Pill(
                      key: const Key('kind-passing'),
                      label: 'Passing chat',
                      icon: Icons.blur_on,
                      selected: !s.saved,
                      onTap: () => _keep(false),
                    ),
                  ],
                ),
              ),
            Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: p.line)),
              ),
              padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          key: const Key('input'),
                          controller: _input,
                          minLines: 1,
                          maxLines: 5,
                          textCapitalization: TextCapitalization.sentences,
                          style: TextStyle(color: p.ink, fontSize: 16),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'Write to Kago...',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                      Glyph(
                        key: const Key('send'),
                        icon: Icons.send_outlined,
                        tip: 'Send',
                        selected: _input.text.trim().isNotEmpty && !_busy,
                        onTap: _busy ? null : _send,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KindSwitch extends StatelessWidget {
  const _KindSwitch({required this.saved, required this.onChanged});

  final bool saved;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    return InkWell(
      key: const Key('kind'),
      onTap: () => onChanged(!saved),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              saved ? Icons.bookmark : Icons.blur_on,
              size: 18,
              color: saved ? p.green : p.faint,
            ),
            const SizedBox(width: 4),
            Text(
              saved ? 'saved' : 'passing',
              style: TextStyle(color: saved ? p.green : p.faint, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final Message message;

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    final bool me = message.user;
    final Widget text = SelectableText(
      message.text,
      style: TextStyle(
        color: me ? p.onBubble : p.ink,
        fontSize: 16,
        height: 1.45,
      ),
    );
    if (me) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(left: 48, top: 6, bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: p.bubble,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(4),
            ),
          ),
          child: text,
        ),
      );
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(right: 40, top: 6, bottom: 6),
        padding: const EdgeInsets.only(left: 12, top: 2, bottom: 2),
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: p.green, width: 2)),
        ),
        child: text,
      ),
    );
  }
}

class _Typing extends StatefulWidget {
  const _Typing();

  @override
  State<_Typing> createState() => _TypingState();
}

class _TypingState extends State<_Typing> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 0, 10),
        child: AnimatedBuilder(
          animation: _c,
          builder: (BuildContext context, Widget? _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (int i = 0; i < 3; i++)
                Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsets.only(right: 5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.green.withValues(
                      alpha:
                          0.25 +
                          0.75 *
                              (1 -
                                  ((_c.value * 3 - i) % 3 - 0.5).abs().clamp(
                                    0,
                                    1,
                                  )),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text, this.danger = false});

  final IconData icon;
  final String text;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    final Color c = danger ? p.danger : p.green;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: c, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: c, fontSize: 14, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _CallCard extends StatelessWidget {
  const _CallCard({
    required this.level,
    required this.contacts,
    required this.message,
    required this.onDismiss,
  });

  final int level;
  final List<Contact> contacts;
  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    final String ask = level >= 2
        ? 'You matter. Would you like to call someone right now?'
        : 'Would it help to talk to someone close to you?';
    return Container(
      key: const Key('call-card'),
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.green, width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.favorite_border, color: p.green, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  ask,
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final Contact c in contacts.take(3))
                Pill(
                  label: c.relation.isEmpty
                      ? c.name
                      : '${c.name} (${c.relation})',
                  icon: Icons.call_outlined,
                  onTap: () => Device.dial(c.phone),
                ),
              if (contacts.isNotEmpty)
                Pill(
                  key: const Key('whatsapp'),
                  label: 'WhatsApp ${contacts.first.name}',
                  icon: Icons.chat_outlined,
                  onTap: () =>
                      Device.open(whatsappLink(contacts.first.phone, message)),
                ),
              if (level >= 2)
                for (final Hotline h in hotlines.take(2))
                  Pill(
                    label: '${h.name} ${h.number}',
                    icon: Icons.support_agent,
                    onTap: () => Device.dial(h.number),
                  ),
              Pill(label: 'Not now', onTap: onDismiss),
            ],
          ),
        ],
      ),
    );
  }
}
