import 'package:flutter/material.dart';

import '../core/backup.dart';
import '../core/data.dart';
import 'app.dart';
import 'cloud.dart';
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
                    GoogleCard(kago: kago),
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

class GoogleCard extends StatefulWidget {
  const GoogleCard({super.key, required this.kago});

  final Kago kago;

  @override
  State<GoogleCard> createState() => _GoogleCardState();
}

class _GoogleCardState extends State<GoogleCard> {
  bool _busy = false;
  String _note = '';

  Profile get _p => widget.kago.profile!;

  Future<void> _run(Future<String> Function() job) async {
    setState(() {
      _busy = true;
      _note = '';
    });
    final String note = await job();
    if (mounted) {
      setState(() {
        _busy = false;
        _note = note;
      });
    }
  }

  Future<String> _connect() async {
    final String? email = await Cloud.signIn();
    if (email == null) return 'Could not connect. Please try again.';
    _p.email = email;
    widget.kago.saveProfile();
    return 'Connected.';
  }

  Future<String> _backup() async {
    final bool ok = await Cloud.upload(packBackup(widget.kago.store));
    return ok ? 'Backed up just now.' : 'Backup failed. Check the internet and try again.';
  }

  Future<String> _restore() async {
    final bool sure = await confirm(
      context,
      'Restore from Google Drive?',
      'Your chats and settings on this phone will be replaced by the backup.',
      yes: 'Restore',
    );
    if (!sure) return '';
    final String? text = await Cloud.download();
    if (text == null) return 'No backup was found for this account.';
    if (!unpackBackup(widget.kago.store, text)) return 'The backup could not be read.';
    widget.kago.reload();
    return 'Restored.';
  }

  Future<String> _disconnect() async {
    await Cloud.signOut();
    _p.email = '';
    widget.kago.saveProfile();
    return 'Disconnected. Your backup stays in your Google Drive.';
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    final bool on = _p.email.isNotEmpty;
    return Container(
      key: const Key('google-account'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.cloud_outlined, color: p.green),
              const SizedBox(width: 10),
              Expanded(child: Body(on ? _p.email : 'Google account (optional)')),
              if (_busy)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 6),
          const Body(
            'Only to move your chats to another phone. The backup is encrypted and kept in a hidden folder of your own Google Drive.',
            faint: true,
            size: 14,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: on
                ? <Widget>[
                    Pill(
                      key: const Key('backup-now'),
                      label: 'Back up now',
                      icon: Icons.cloud_upload_outlined,
                      strong: true,
                      onTap: _busy ? null : () => _run(_backup),
                    ),
                    Pill(
                      key: const Key('restore'),
                      label: 'Restore',
                      icon: Icons.cloud_download_outlined,
                      onTap: _busy ? null : () => _run(_restore),
                    ),
                    Pill(
                      label: 'Disconnect',
                      onTap: _busy ? null : () => _run(_disconnect),
                    ),
                  ]
                : <Widget>[
                    Pill(
                      key: const Key('connect-google'),
                      label: 'Connect Google account',
                      icon: Icons.login,
                      strong: true,
                      onTap: _busy ? null : () => _run(_connect),
                    ),
                  ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            child: _note.isEmpty
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Body(_note, faint: true, size: 14),
                  ),
          ),
        ],
      ),
    );
  }
}
