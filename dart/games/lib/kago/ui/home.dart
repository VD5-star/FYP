import 'dart:async';

import 'package:flutter/material.dart';

import '../core/data.dart';
import 'account.dart';
import 'app.dart';
import 'chat.dart';
import 'face.dart';
import 'games.dart';
import 'palette.dart';
import 'parts.dart';
import 'reminders.dart';

String when(DateTime? t) {
  if (t == null) return '';
  final Duration d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return '${d.inMinutes} min ago';
  if (d.inDays < 1) return '${d.inHours} h ago';
  if (d.inDays == 1) return 'yesterday';
  if (d.inDays < 30) return '${d.inDays} days ago';
  return '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.kago});

  final Kago kago;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<ChatScreenState> _chat = GlobalKey<ChatScreenState>();
  int _tab = 0;

  void _goChat() {
    if (_tab == 0) {
      _chatOptions();
      return;
    }
    setState(() => _tab = 0);
    unawaited(FaceWatch.instance.start());
  }

  void _goAccount() {
    if (_tab == 1) return;
    setState(() => _tab = 1);
    unawaited(FaceWatch.instance.stop());
  }

  void _goReminders() {
    if (_tab == 2) return;
    setState(() => _tab = 2);
    unawaited(FaceWatch.instance.stop());
  }

  void _games() {
    showGamesPanel(context, (run) {
      if (_tab != 0) setState(() => _tab = 0);
      _chat.currentState?.played(run);
    });
  }

  void _chatOptions() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Hue.of(context).base,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext c) => ChatsSheet(
        kago: widget.kago,
        onNew: (bool saved) {
          Navigator.of(c).pop();
          _chat.currentState?.newChat(saved: saved);
        },
        onOpen: (Session s) {
          Navigator.of(c).pop();
          _chat.currentState?.open(s);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: <Widget>[
          ChatScreen(key: _chat, kago: widget.kago),
          AccountScreen(kago: widget.kago, onWiped: () => _chat.currentState?.newChat()),
          RemindersScreen(kago: widget.kago),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: p.base,
          border: Border(top: BorderSide(color: p.line)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _NavButton(
                    key: const Key('nav-games'),
                    icon: Icons.sports_esports_outlined,
                    label: 'Games',
                    onTap: _games,
                  ),
                ),
                Expanded(
                  child: _NavButton(
                    key: const Key('nav-reminders'),
                    icon: Icons.notifications_none,
                    lit: Icons.notifications,
                    label: 'Reminders',
                    selected: _tab == 2,
                    onTap: _goReminders,
                  ),
                ),
                Expanded(
                  child: _NavButton(
                    key: const Key('nav-chat'),
                    icon: Icons.chat_bubble_outline,
                    lit: Icons.chat_bubble,
                    label: 'Kago',
                    selected: _tab == 0,
                    big: true,
                    onTap: _goChat,
                  ),
                ),
                Expanded(
                  child: _NavButton(
                    key: const Key('nav-account'),
                    icon: Icons.person_outline,
                    lit: Icons.person,
                    label: 'You',
                    selected: _tab == 1,
                    onTap: _goAccount,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.lit,
    this.selected = false,
    this.big = false,
  });

  final IconData icon;
  final IconData? lit;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    final Color c = selected ? p.green : p.dim;
    return InkResponse(
      onTap: onTap,
      radius: 36,
      child: Semantics(
        button: true,
        label: label,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: EdgeInsets.symmetric(horizontal: big ? 18 : 10, vertical: 4),
              decoration: BoxDecoration(
                color: selected ? p.green.withValues(alpha: 0.16) : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(selected ? (lit ?? icon) : icon, color: c, size: big ? 30 : 26),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(color: c, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ChatsSheet extends StatefulWidget {
  const ChatsSheet({
    super.key,
    required this.kago,
    required this.onNew,
    required this.onOpen,
    this.side = false,
  });

  final Kago kago;
  final ValueChanged<bool> onNew;
  final ValueChanged<Session> onOpen;
  final bool side;

  @override
  State<ChatsSheet> createState() => _ChatsSheetState();
}

class _ChatsSheetState extends State<ChatsSheet> {
  late List<Session> _chats = _saved();

  List<Session> _saved() =>
      widget.kago.store.sessions().where((Session s) => s.saved).toList();

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    final String current = widget.kago.brain?.session.id ?? '';
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * (widget.side ? 1 : 0.75),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (widget.side)
                const Padding(
                  padding: EdgeInsets.fromLTRB(4, 6, 4, 0),
                  child: Heading('Your chats', size: 22),
                )
              else
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: p.line,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Pill(
                      key: const Key('new-chat'),
                      label: 'Saved chat',
                      icon: Icons.bookmark_border,
                      strong: true,
                      wide: true,
                      onTap: () => widget.onNew(true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Pill(
                      key: const Key('new-passing'),
                      label: 'Passing chat',
                      icon: Icons.blur_on,
                      wide: true,
                      onTap: () => widget.onNew(false),
                    ),
                  ),
                ],
              ),
              const Label('Saved chats'),
              Flexible(
                child: _chats.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: Body('Saved chats will appear here.', faint: true),
                      )
                    : ListView(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        children: <Widget>[
                          for (final Session s in _chats)
                            Line(
                              title: s.title,
                              detail: s.id == current ? 'open now' : when(s.last),
                              icon: Icons.chat_bubble_outline,
                              lit: s.id == current,
                              onTap: () {
                                if (s.id != current) {
                                  widget.onOpen(s);
                                } else {
                                  Navigator.of(context).pop();
                                }
                              },
                              trailing: Glyph(
                                icon: Icons.delete_outline,
                                tip: 'Delete chat',
                                size: 20,
                                onTap: () async {
                                  final bool ok = await confirm(
                                    context,
                                    'Delete this chat?',
                                    'It will be removed from this phone for good.',
                                  );
                                  if (!ok) return;
                                  widget.kago.store.deleteSession(s.id);
                                  if (s.id == current) {
                                    widget.kago.brain?.session.saved = false;
                                  }
                                  setState(() => _chats = _saved());
                                  if (s.id == current) widget.onNew(true);
                                },
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
