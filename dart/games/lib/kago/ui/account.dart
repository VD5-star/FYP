import 'package:flutter/material.dart';

import '../core/data.dart';
import 'app.dart';
import 'contacts.dart';
import 'device.dart';
import 'logo.dart';
import 'motion.dart';
import 'music_screen.dart';
import 'palette.dart';
import 'parts.dart';
import 'settings.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key, required this.kago, required this.onWiped});

  final Kago kago;
  final VoidCallback onWiped;

  void _go(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    return ListenableBuilder(
      listenable: kago,
      builder: (BuildContext context, Widget? _) {
        final Profile? me = kago.profile;
        if (me == null) return const SizedBox();
        final List<Contact> people = kago.store.contacts();
        final String initial = me.callName.isEmpty
            ? '?'
            : me.callName[0].toUpperCase();
        return SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: <Widget>[
                  for (final (int i, Widget w) in <Widget>[
                    Row(
                      children: <Widget>[
                        CircleAvatar(
                          radius: 34,
                          backgroundColor: p.green.withValues(alpha: 0.2),
                          child: Text(
                            initial,
                            style: TextStyle(
                              color: p.green,
                              fontSize: 30,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Heading(me.callName, size: 24),
                              const SizedBox(height: 4),
                              Body(
                                '${me.name.isEmpty ? '' : '${me.name}, '}${me.age}',
                                faint: true,
                              ),
                            ],
                          ),
                        ),
                        Logo(size: 54),
                      ],
                    ),
                    const Label('Account'),
                    Line(
                      key: const Key('google-account'),
                      title: 'Google account',
                      detail: 'Optional. Only needed to move your chats to another phone. Coming soon.',
                      icon: Icons.mail_outline,
                    ),
                    const Label('Help right now'),
                    for (final Hotline h in hotlines)
                      Line(
                        title: '${h.name}  ${h.number}',
                        detail: h.detail,
                        icon: Icons.call_outlined,
                        onTap: () => Device.dial(h.number),
                      ),
                    const Label('Your people'),
                    Line(
                      key: const Key('open-contacts'),
                      title: 'Emergency contacts',
                      detail: people.isEmpty
                          ? 'Add someone you trust'
                          : people
                                .map((Contact c) => c.name)
                                .take(3)
                                .join(', '),
                      icon: Icons.contact_phone_outlined,
                      onTap: () => _go(context, ContactsScreen(kago: kago)),
                    ),
                    const Label('More'),
                    Line(
                      key: const Key('open-music'),
                      title: 'Music',
                      detail: 'Play your own calm music',
                      icon: Icons.music_note_outlined,
                      onTap: () => _go(context, const MusicScreen()),
                    ),
                    Line(
                      key: const Key('open-settings'),
                      title: 'Settings and privacy',
                      detail:
                          'Your details, lock, reminders, camera, your data',
                      icon: Icons.settings_outlined,
                      onTap: () => _go(
                        context,
                        SettingsScreen(
                          kago: kago,
                          onWiped: ({bool saved = true}) => onWiped(),
                        ),
                      ),
                    ),
                  ].indexed)
                    Rise(delay: 30 * i, child: w),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
