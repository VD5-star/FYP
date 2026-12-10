import 'package:flutter/material.dart';

import '../core/backup.dart';
import '../core/data.dart';
import 'app.dart';
import 'contacts.dart';
import 'cloud.dart';
import 'device.dart';
import 'palette.dart';
import 'parts.dart';

const String terms = '''
Kago is an automated program, not a person, a doctor or a licensed therapist. It is here to listen, talk things through and suggest small things that may help.

Kago is not an emergency service. If you are in danger, call 999.

To understand you better, PsyBot uses the front (face) camera while you talk, to read your mood from your expressions. The pictures are read on the phone and never saved or sent anywhere.

Your chats stay on this phone. There is no account. The only thing sent is a technical report when the app crashes, which never includes your messages, and you can turn it off in Settings. The mood camera can also be turned off in Settings. You can delete your chats and everything Kago has learned about you at any time in Settings.

PsyBot is part of a university research project. If you agree, anonymous scores (no names, no messages) may be used for that research and are deleted when it ends.

PsyBot is for adults aged 18 and over.''';

class Onboarding extends StatefulWidget {
  const Onboarding({super.key, required this.kago});

  final Kago kago;

  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  int _step = 0;
  bool _agree = false;
  final TextEditingController _nick = TextEditingController();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _age = TextEditingController();
  List<Contact> _contacts = <Contact>[];
  bool _text = false;
  bool _research = false;
  String _email = '';
  bool _cloudBusy = false;
  String _cloudNote = '';

  int? get _years => int.tryParse(_age.text.trim());

  bool get _aboutOk =>
      _nick.text.trim().isNotEmpty && (_years ?? 0) >= 18 && (_years ?? 0) < 120;

  @override
  void dispose() {
    _nick.dispose();
    _name.dispose();
    _age.dispose();
    super.dispose();
  }

  void _finish() {
    widget.kago.welcome(
      Profile(
        nickname: _nick.text.trim(),
        name: _name.text.trim(),
        age: _years ?? 18,
        textConsent: _text,
        researchConsent: _research,
        email: _email,
      ),
      _contacts,
    );
  }

  Future<void> _toggleText(bool on) async {
    if (on && _contacts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one contact first.')),
      );
      return;
    }
    if (on) await Device.askText();
    setState(() => _text = on);
  }

  Future<void> _connect() async {
    setState(() {
      _cloudBusy = true;
      _cloudNote = '';
    });
    final String? email = await Cloud.signIn();
    if (!mounted) return;
    setState(() {
      _cloudBusy = false;
      if (email == null) {
        _cloudNote = 'Could not connect. You can do it later from the You tab.';
      } else {
        _email = email;
      }
    });
  }

  Future<void> _restore() async {
    setState(() {
      _cloudBusy = true;
      _cloudNote = '';
    });
    final String? email = await Cloud.signIn();
    final String? text = email == null ? null : await Cloud.download();
    if (!mounted) return;
    if (text != null && unpackBackup(widget.kago.store, text)) {
      widget.kago.reload();
      return;
    }
    setState(() {
      _cloudBusy = false;
      _cloudNote = email == null
          ? 'Could not connect to Google.'
          : 'No backup was found for $email.';
    });
  }

  Widget _cloudLine() {
    if (_cloudBusy) {
      return const Padding(
        padding: EdgeInsets.only(top: 10),
        child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (_cloudNote.isEmpty) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Body(_cloudNote, faint: true, size: 14),
    );
  }

  Widget _welcome() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Heading('Hi, I am Kago.', size: 30),
        const SizedBox(height: 6),
        const Body('Your mental-wellbeing assistant.'),
        const Label('Before we start'),
        const Body(terms),
        const SizedBox(height: 16),
        CheckboxListTile(
          key: const Key('agree'),
          value: _agree,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          onChanged: (bool? v) => setState(() => _agree = v ?? false),
          title: const Body('I understand and agree'),
        ),
        const SizedBox(height: 8),
        Pill(
          key: const Key('restore-google'),
          label: 'Used PsyBot before? Restore from Google',
          icon: Icons.cloud_download_outlined,
          onTap: _agree && !_cloudBusy ? _restore : null,
        ),
        _cloudLine(),
      ],
    );
  }

  Widget _about() {
    final Palette p = Hue.of(context);
    final int? y = _years;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Heading('About you'),
        const SizedBox(height: 6),
        const Body('Kago uses this to talk to you the right way. It stays on this phone.'),
        const SizedBox(height: 20),
        TextField(
          key: const Key('nickname'),
          controller: _nick,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'What should Kago call you?',
            hintText: 'a nickname is fine',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'First name (optional)',
            hintText: 'used only in an emergency text',
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          key: const Key('age'),
          controller: _age,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Age'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 18),
        Pill(
          key: const Key('connect-google-start'),
          label: _email.isEmpty ? 'Connect Google account (optional)' : 'Connected: $_email',
          icon: _email.isEmpty ? Icons.login : Icons.check_circle_outline,
          selected: _email.isNotEmpty,
          onTap: _email.isEmpty && !_cloudBusy ? _connect : null,
        ),
        const SizedBox(height: 6),
        const Body(
          'Only to back up your chats to your own Google Drive and move them to another phone.',
          faint: true,
          size: 14,
        ),
        _cloudLine(),
        if (y != null && y < 18) ...<Widget>[
          const SizedBox(height: 14),
          Text(
            'Sorry, PsyBot is only for adults aged 18 and over. If you are '
            'struggling, please talk to a parent, a teacher you trust, or call '
            'Talian Kasih at 15999.',
            style: TextStyle(color: p.danger, fontSize: 15, height: 1.4),
          ),
        ],
      ],
    );
  }

  Widget _people() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Heading('Your people'),
        const SizedBox(height: 6),
        const Body(
          'Who would you want to reach when things get hard? Put them in order, '
          'and choose when each one fits. You can change this later from the '
          'side menu.',
        ),
        const SizedBox(height: 12),
        ContactList(
          contacts: _contacts,
          onChanged: (List<Contact> next) => setState(() {
            _contacts = next;
            if (next.isEmpty) _text = false;
          }),
        ),
        const Label('Always available'),
        const HotlineList(),
      ],
    );
  }

  Widget _safety() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Heading('Safety'),
        const SizedBox(height: 6),
        const Body(
          'Kago never calls anyone for you; calls are always your choice. You '
          'can allow one exception:',
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          key: const Key('text-consent'),
          value: _text,
          contentPadding: EdgeInsets.zero,
          onChanged: _toggleText,
          title: const Body('Emergency text'),
          subtitle: const Body(
            'Only if you clearly say you are about to seriously harm yourself, '
            'PsyBot will send a text to your first contact, without asking, '
            'saying you need help right now. Kago keeps talking with you.',
            faint: true,
            size: 14,
          ),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          key: const Key('research-consent'),
          value: _research,
          contentPadding: EdgeInsets.zero,
          onChanged: (bool v) => setState(() => _research = v),
          title: const Body('Help the research'),
          subtitle: const Body(
            'Save anonymous mood scores (no names, no messages) for the '
            'university study. Deleted when the study ends.',
            faint: true,
            size: 14,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> steps = <Widget>[_welcome(), _about(), _people(), _safety()];
    final bool canGo = switch (_step) {
      0 => _agree,
      1 => _aboutOk,
      _ => true,
    };
    final bool last = _step == steps.length - 1;
    final Palette p = Hue.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Row(
                    children: <Widget>[
                      for (int i = 0; i < steps.length; i++)
                        Expanded(
                          child: Container(
                            height: 3,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            color: i <= _step ? p.green : p.line,
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                    child: steps[_step],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  child: Row(
                    children: <Widget>[
                      if (_step > 0)
                        Pill(
                          label: 'Back',
                          onTap: () => setState(() => _step--),
                        ),
                      const Spacer(),
                      Pill(
                        key: const Key('next'),
                        label: last
                            ? 'Start talking'
                            : (_step == 2 && _contacts.isEmpty ? 'Skip for now' : 'Continue'),
                        strong: true,
                        onTap: canGo
                            ? () => last ? _finish() : setState(() => _step++)
                            : null,
                      ),
                    ],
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
