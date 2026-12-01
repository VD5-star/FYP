import 'package:flutter/material.dart';

import '../core/data.dart';
import 'app.dart';
import 'contacts.dart';
import 'music_screen.dart';
import 'palette.dart';
import 'parts.dart';
import 'settings.dart';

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

class SideMenu extends StatefulWidget {
  const SideMenu({
    super.key,
    required this.kago,
    required this.onNew,
    required this.onOpen,
  });

  final Kago kago;
  final void Function({bool saved}) onNew;
  final ValueChanged<Session> onOpen;

  @override
  State<SideMenu> createState() => _SideMenuState();
}

class _SideMenuState extends State<SideMenu> {
  late List<Session> _chats = widget.kago.store.sessions();

  void _go(Widget page) {
    final NavigatorState nav = Navigator.of(context);
    nav.pop();
    nav.push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    final String current = widget.kago.brain?.session.id ?? '';
    return Drawer(
      backgroundColor: p.base,
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Heading('Kago', size: 24, green: true),
              const SizedBox(height: 16),
              Pill(
                key: const Key('new-chat'),
                label: 'New chat',
                icon: Icons.add,
                strong: true,
                wide: true,
                onTap: () {
                  Navigator.of(context).pop();
                  widget.onNew();
                },
              ),
              const Label('Saved chats'),
              Expanded(
                child: _chats.isEmpty
                    ? const Body('Saved chats will appear here.', faint: true)
                    : ListView(
                        padding: EdgeInsets.zero,
                        children: <Widget>[
                          for (final Session s in _chats)
                            Line(
                              title: s.title,
                              detail: s.id == current
                                  ? 'open now'
                                  : when(s.last),
                              icon: Icons.chat_bubble_outline,
                              lit: s.id == current,
                              onTap: () {
                                Navigator.of(context).pop();
                                if (s.id != current) widget.onOpen(s);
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
                                  setState(
                                    () => _chats = widget.kago.store.sessions(),
                                  );
                                  if (s.id == current) widget.onNew();
                                },
                              ),
                            ),
                        ],
                      ),
              ),
              Divider(color: p.line, height: 24),
              Line(
                key: const Key('open-music'),
                title: 'Music',
                icon: Icons.music_note_outlined,
                onTap: () => _go(const MusicScreen()),
              ),
              Line(
                key: const Key('open-contacts'),
                title: 'Emergency contacts',
                icon: Icons.contact_phone_outlined,
                onTap: () => _go(ContactsScreen(kago: widget.kago)),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: Gear(
                  key: const Key('open-settings'),
                  onTap: () => _go(
                    SettingsScreen(kago: widget.kago, onWiped: widget.onNew),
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
