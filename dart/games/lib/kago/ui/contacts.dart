import 'package:flutter/material.dart';

import '../core/data.dart';
import 'app.dart';
import 'device.dart';
import 'palette.dart';
import 'parts.dart';

Future<Contact?> editContact(BuildContext context, {Contact? old}) {
  return showModalBottomSheet<Contact>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Hue.of(context).panel,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (BuildContext c) => Hue(
      palette: Hue.of(context),
      child: _Editor(old: old),
    ),
  );
}

class _Editor extends StatefulWidget {
  const _Editor({this.old});

  final Contact? old;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late final TextEditingController _name = TextEditingController(
    text: widget.old?.name,
  );
  late final TextEditingController _relation = TextEditingController(
    text: widget.old?.relation,
  );
  late final TextEditingController _phone = TextEditingController(
    text: widget.old?.phone,
  );
  late final Set<Situation> _when = <Situation>{
    ...?widget.old?.situations,
    if (widget.old == null) Situation.anytime,
  };

  bool get _ok =>
      _name.text.trim().isNotEmpty &&
      RegExp(r'^\+?[0-9 \-]{3,}$').hasMatch(_phone.text.trim()) &&
      _when.isNotEmpty;

  @override
  void dispose() {
    _name.dispose();
    _relation.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Heading(widget.old == null ? 'Add a contact' : 'Edit contact', size: 22),
            const SizedBox(height: 16),
            TextField(
              key: const Key('contact-name'),
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _relation,
              decoration: const InputDecoration(
                labelText: 'Relation (optional)',
                hintText: 'mother, brother, friend, doctor...',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('contact-phone'),
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone number'),
              onChanged: (_) => setState(() {}),
            ),
            const Label('Call them when I am'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final Situation s in Situation.values)
                  Pill(
                    label: situationNames[s]!,
                    selected: _when.contains(s),
                    onTap: () => setState(() {
                      if (!_when.remove(s)) _when.add(s);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Pill(
              key: const Key('contact-save'),
              label: 'Save',
              strong: true,
              wide: true,
              onTap: _ok
                  ? () => Navigator.of(context).pop(
                      Contact(
                        name: _name.text.trim(),
                        relation: _relation.text.trim(),
                        phone: _phone.text.trim(),
                        situations: _when,
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class ContactList extends StatelessWidget {
  const ContactList({super.key, required this.contacts, required this.onChanged});

  final List<Contact> contacts;
  final ValueChanged<List<Contact>> onChanged;

  @override
  Widget build(BuildContext context) {
    final Palette p = Hue.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (contacts.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Body('No contacts yet.', faint: true),
          ),
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          onReorderItem: (int from, int to) {
            final List<Contact> next = List<Contact>.of(contacts);
            final Contact c = next.removeAt(from);
            next.insert(to, c);
            onChanged(next);
          },
          children: <Widget>[
            for (int i = 0; i < contacts.length; i++)
              Row(
                key: ValueKey<Contact>(contacts[i]),
                children: <Widget>[
                  Text(
                    '${i + 1}',
                    style: TextStyle(
                      color: p.green,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Line(
                      title: contacts[i].relation.isEmpty
                          ? contacts[i].name
                          : '${contacts[i].name} · ${contacts[i].relation}',
                      detail:
                          '${contacts[i].phone} · ${contacts[i].situations.map((Situation s) => situationNames[s]).join(', ')}',
                      onTap: () async {
                        final Contact? c = await editContact(
                          context,
                          old: contacts[i],
                        );
                        if (c == null) return;
                        final List<Contact> next = List<Contact>.of(contacts);
                        next[i] = c;
                        onChanged(next);
                      },
                    ),
                  ),
                  Glyph(
                    icon: Icons.delete_outline,
                    tip: 'Remove',
                    size: 22,
                    onTap: () {
                      final List<Contact> next = List<Contact>.of(contacts)
                        ..removeAt(i);
                      onChanged(next);
                    },
                  ),
                  ReorderableDragStartListener(
                    index: i,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Icon(Icons.drag_handle, color: p.faint),
                    ),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: Pill(
            key: const Key('contact-add'),
            label: 'Add contact',
            icon: Icons.person_add_alt,
            onTap: () async {
              final Contact? c = await editContact(context);
              if (c != null) onChanged(<Contact>[...contacts, c]);
            },
          ),
        ),
      ],
    );
  }
}

class HotlineList extends StatelessWidget {
  const HotlineList({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        for (final Hotline h in hotlines)
          Line(
            title: '${h.name} · ${h.number}',
            detail: h.detail,
            icon: Icons.call_outlined,
            onTap: () => Device.dial(h.number),
          ),
      ],
    );
  }
}

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key, required this.kago});

  final Kago kago;

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  late List<Contact> _list = widget.kago.store.contacts();

  @override
  Widget build(BuildContext context) {
    return Screen(
      title: 'Emergency contacts',
      children: <Widget>[
        const Body(
          'People Kago can suggest you call, in this order. Drag to reorder. '
          'The first one marked "in danger" (or the first on the list) is the '
          'one who gets the automatic text in an extreme emergency, if you '
          'turned that on.',
        ),
        const Label('Your people'),
        ContactList(
          contacts: _list,
          onChanged: (List<Contact> next) {
            widget.kago.store.saveContacts(next);
            setState(() => _list = next);
          },
        ),
        const Label('Malaysia helplines'),
        const HotlineList(),
      ],
    );
  }
}
