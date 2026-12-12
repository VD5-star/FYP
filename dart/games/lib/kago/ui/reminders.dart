import 'package:flutter/material.dart';

import '../core/data.dart';
import 'app.dart';
import 'nudge.dart';
import 'palette.dart';
import 'parts.dart';

class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key, required this.kago});

  final Kago kago;

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen>
    with WidgetsBindingObserver {
  Profile get _p => widget.kago.profile!;
  bool _onTime = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final bool was = _onTime;
    final bool ok = await Nudge.onTime();
    if (ok && !was) await Nudge.schedule(_p);
    if (mounted && ok != _onTime) setState(() => _onTime = ok);
  }

  Future<void> _askOnTime() async {
    final bool ok = await Nudge.askOnTime();
    if (ok) await Nudge.schedule(_p);
    if (mounted) setState(() => _onTime = ok);
  }

  void _save() {
    widget.kago.saveProfile();
    if (mounted) setState(() {});
    _check();
  }

  void _say(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _allowed() async {
    if (await Nudge.ask()) return true;
    _say('Allow notifications for PsyBot in the phone settings first.');
    return false;
  }

  Future<void> _cheer(bool on) async {
    if (on && !await _allowed()) return;
    _p.cheer = on;
    _save();
  }

  Future<int?> _pick(int minutes) async {
    final TimeOfDay? t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    return t == null ? null : t.hour * 60 + t.minute;
  }

  Future<void> _edit(Ping? old) async {
    final Ping? made = await showModalBottomSheet<Ping>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Hue.of(context).base,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext c) => PingSheet(start: old),
    );
    if (made == null) return;
    if (!await _allowed()) return;
    final int i = old == null ? -1 : _p.pings.indexWhere((Ping x) => x.id == old.id);
    if (i >= 0) {
      _p.pings[i] = made;
    } else {
      _p.pings.add(made);
    }
    _save();
  }

  Future<void> _remove(Ping x) async {
    final bool ok = await confirm(
      context,
      'Delete this reminder?',
      x.when,
      yes: 'Delete',
    );
    if (!ok) return;
    _p.pings.removeWhere((Ping y) => y.id == x.id);
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: <Widget>[
                const Heading('Reminders', size: 26),
                const SizedBox(height: 6),
                const Body(
                  'Kago can send you a short note at the times you choose. '
                  'Everything stays on this phone.',
                  faint: true,
                ),
                const Label('Daily encouragement'),
                SwitchListTile(
                  key: const Key('cheer'),
                  value: _p.cheer,
                  contentPadding: EdgeInsets.zero,
                  onChanged: _cheer,
                  title: const Body('Morning and evening messages'),
                  subtitle: const Body(
                    'A kind, encouraging line every morning and evening.',
                    faint: true,
                    size: 14,
                  ),
                ),
                if (_p.cheer) ...<Widget>[
                  Line(
                    key: const Key('cheer-am'),
                    title: 'Morning',
                    detail: clock(_p.cheerAm),
                    icon: Icons.wb_sunny_outlined,
                    onTap: () async {
                      final int? m = await _pick(_p.cheerAm);
                      if (m == null) return;
                      _p.cheerAm = m;
                      _save();
                    },
                  ),
                  Line(
                    key: const Key('cheer-pm'),
                    title: 'Evening',
                    detail: clock(_p.cheerPm),
                    icon: Icons.nightlight_outlined,
                    onTap: () async {
                      final int? m = await _pick(_p.cheerPm);
                      if (m == null) return;
                      _p.cheerPm = m;
                      _save();
                    },
                  ),
                ],
                const Label('Your reminders'),
                if (_p.pings.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Body(
                      'For example every 3 days, or every Friday at 8:00 PM, to talk '
                      'to Kago or to reach out to someone.',
                      faint: true,
                      size: 14,
                    ),
                  ),
                for (final Ping x in _p.pings)
                  Line(
                    title: x.when,
                    detail: x.what,
                    icon: x.reach ? Icons.people_outline : Icons.chat_bubble_outline,
                    onTap: () => _edit(x),
                    trailing: Glyph(
                      icon: Icons.delete_outline,
                      tip: 'Delete reminder',
                      size: 20,
                      onTap: () => _remove(x),
                    ),
                  ),
                if (!_onTime && (_p.cheer || _p.pings.isNotEmpty))
                  Line(
                    key: const Key('on-time'),
                    title: 'Get them on time',
                    detail: 'Android can delay reminders by up to an hour. '
                        'Tap and allow "Alarms and reminders" for PsyBot.',
                    icon: Icons.alarm_on_outlined,
                    onTap: _askOnTime,
                  ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Pill(
                    key: const Key('add-ping'),
                    label: 'Add reminder',
                    icon: Icons.add_alarm,
                    strong: true,
                    onTap: () => _edit(null),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Reminders are gentle notes, not an emergency service. If you are '
                  'in danger, call 999.',
                  style: TextStyle(color: p.dim, fontSize: 13, height: 1.4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PingSheet extends StatefulWidget {
  const PingSheet({super.key, this.start});

  final Ping? start;

  @override
  State<PingSheet> createState() => _PingSheetState();
}

class _PingSheetState extends State<PingSheet> {
  late bool _byDays = (widget.start?.everyDays ?? 3) > 0;
  late int _every = (widget.start?.everyDays ?? 0) > 0 ? widget.start!.everyDays : 3;
  late final Set<int> _days = <int>{...?widget.start?.weekdays};
  late final List<int> _times = <int>[...?widget.start?.times];
  late bool _reach = widget.start?.reach ?? false;

  bool get _ok => _times.isNotEmpty && (_byDays || _days.isNotEmpty);

  Future<void> _addTime() async {
    final TimeOfDay? t = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 20, minute: 0),
    );
    if (t == null) return;
    final int m = t.hour * 60 + t.minute;
    if (_times.contains(m)) return;
    setState(() => _times
      ..add(m)
      ..sort());
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Heading(widget.start == null ? 'New reminder' : 'Edit reminder', size: 22),
              const Label('Repeat'),
              Wrap(
                spacing: 8,
                children: <Widget>[
                  Pill(
                    key: const Key('ping-days'),
                    label: 'Every few days',
                    selected: _byDays,
                    onTap: () => setState(() => _byDays = true),
                  ),
                  Pill(
                    key: const Key('ping-week'),
                    label: 'On weekdays',
                    selected: !_byDays,
                    onTap: () => setState(() => _byDays = false),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_byDays)
                Row(
                  children: <Widget>[
                    Glyph(
                      icon: Icons.remove,
                      tip: 'Fewer days',
                      onTap: () => setState(() => _every = _every > 1 ? _every - 1 : 1),
                    ),
                    Expanded(
                      child: Center(
                        child: Body(
                          _every == 1 ? 'Every day' : 'Every $_every days',
                          key: const Key('ping-every'),
                        ),
                      ),
                    ),
                    Glyph(
                      icon: Icons.add,
                      tip: 'More days',
                      onTap: () => setState(() => _every = _every < 30 ? _every + 1 : 30),
                    ),
                  ],
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (int d = 1; d <= 7; d++)
                      Pill(
                        key: Key('day-$d'),
                        label: Ping.dayNames[d - 1],
                        selected: _days.contains(d),
                        onTap: () => setState(() {
                          if (!_days.remove(d)) _days.add(d);
                        }),
                      ),
                  ],
                ),
              const Label('Times'),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final int m in _times)
                    Pill(
                      label: clock(m),
                      icon: Icons.close,
                      onTap: () => setState(() => _times.remove(m)),
                    ),
                  Pill(
                    key: const Key('ping-time'),
                    label: 'Add time',
                    icon: Icons.add,
                    onTap: _addTime,
                  ),
                ],
              ),
              const Label('Remind me to'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  Pill(
                    key: const Key('ping-talk'),
                    label: 'Talk to Kago',
                    icon: Icons.chat_bubble_outline,
                    selected: !_reach,
                    onTap: () => setState(() => _reach = false),
                  ),
                  Pill(
                    key: const Key('ping-reach'),
                    label: 'Reach out to someone',
                    icon: Icons.people_outline,
                    selected: _reach,
                    onTap: () => setState(() => _reach = true),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: <Widget>[
                  if (!_ok)
                    Expanded(
                      child: Text(
                        _times.isEmpty ? 'Add at least one time.' : 'Pick at least one day.',
                        style: TextStyle(color: p.dim, fontSize: 13),
                      ),
                    )
                  else
                    const Spacer(),
                  Pill(
                    key: const Key('ping-save'),
                    label: 'Save',
                    strong: true,
                    onTap: _ok
                        ? () => Navigator.of(context).pop(
                            Ping(
                              id: widget.start?.id,
                              everyDays: _byDays ? _every : 0,
                              weekdays: _byDays ? <int>{} : Set<int>.of(_days),
                              times: List<int>.of(_times),
                              reach: _reach,
                              from: widget.start?.from,
                            ),
                          )
                        : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
