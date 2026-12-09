import 'dart:convert';
import 'dart:io';

import 'data.dart';
import 'seal.dart';

class Store {
  Store(this.root, {this.seal});

  final Directory root;
  final Seal? seal;

  Object? _decode(File f) {
    final String raw = f.readAsStringSync();
    final Seal? s = seal;
    return jsonDecode(s == null ? raw : s.open(raw));
  }

  File _file(String name) => File('${root.path}/$name');
  Directory get _chats => Directory('${root.path}/chats');

  Object? _read(String name) {
    final File f = _file(name);
    if (!f.existsSync()) return null;
    try {
      return _decode(f);
    } catch (_) {
      return null;
    }
  }

  void _write(String name, Object? value) {
    final File f = _file(name);
    f.parent.createSync(recursive: true);
    final File tmp = File('${f.path}.tmp');
    final String text = jsonEncode(value);
    tmp.writeAsStringSync(seal?.close(text) ?? text, flush: true);
    tmp.renameSync(f.path);
  }

  Map<String, Object?>? _map(String name) {
    final Object? v = _read(name);
    return v is Map ? v.cast<String, Object?>() : null;
  }

  Profile? profile() {
    final Map<String, Object?>? j = _map('profile.json');
    return j == null ? null : Profile.fromJson(j);
  }

  void saveProfile(Profile p) => _write('profile.json', p.toJson());

  List<Contact> contacts() {
    final Object? v = _read('contacts.json');
    if (v is! List) return <Contact>[];
    return <Contact>[
      for (final Object? c in v)
        if (c is Map) Contact.fromJson(c.cast<String, Object?>()),
    ];
  }

  void saveContacts(List<Contact> list) => _write('contacts.json', <Object?>[
    for (final Contact c in list) c.toJson(),
  ]);

  Reading picture() {
    final Map<String, Object?>? j = _map('picture.json');
    return j == null ? Reading() : Reading.fromJson(j);
  }

  void savePicture(Reading r) => _write('picture.json', r.toJson());

  List<Score> scores() {
    final Object? v = _read('scores.json');
    if (v is! List) return <Score>[];
    return <Score>[
      for (final Object? s in v)
        if (s is Map) Score.fromJson(s.cast<String, Object?>()),
    ];
  }

  void addScore(Score s) =>
      _write('scores.json', <Object?>[
        for (final Score o in scores()) o.toJson(),
        s.toJson(),
      ]);

  List<Play> plays() {
    final Object? v = _read('plays.json');
    if (v is! List) return <Play>[];
    return <Play>[
      for (final Object? p in v)
        if (p is Map) Play.fromJson(p.cast<String, Object?>()),
    ];
  }

  void addPlay(Play p) => _write('plays.json', <Object?>[
    for (final Play o in plays()) o.toJson(),
    p.toJson(),
  ]);

  List<Session> sessions() {
    if (!_chats.existsSync()) return <Session>[];
    final List<Session> out = <Session>[];
    for (final FileSystemEntity f in _chats.listSync()) {
      if (f is! File || !f.path.endsWith('.json')) continue;
      try {
        final Object? j = _decode(f);
        if (j is Map) out.add(Session.fromJson(j.cast<String, Object?>()));
      } catch (_) {}
    }
    out.sort((Session a, Session b) {
      final DateTime x = a.last ?? DateTime(0);
      final DateTime y = b.last ?? DateTime(0);
      return y.compareTo(x);
    });
    return out;
  }

  void saveSession(Session s) {
    if (!s.saved || s.messages.isEmpty) return;
    _write('chats/${s.id}.json', s.toJson());
  }

  void deleteSession(String id) {
    final File f = _file('chats/$id.json');
    if (f.existsSync()) f.deleteSync();
  }

  void deleteSessions() {
    if (_chats.existsSync()) _chats.deleteSync(recursive: true);
  }

  void forget() {
    for (final String n in <String>['picture.json', 'scores.json', 'plays.json']) {
      final File f = _file(n);
      if (f.existsSync()) f.deleteSync();
    }
  }

  Map<String, String> exportAll() {
    final Map<String, String> out = <String, String>{};
    if (!root.existsSync()) return out;
    for (final FileSystemEntity f in root.listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.json')) continue;
      try {
        final String name = f.path
            .substring(root.path.length + 1)
            .replaceAll(String.fromCharCode(92), '/');
        out[name] = jsonEncode(_decode(f));
      } catch (_) {}
    }
    return out;
  }

  void importAll(Map<String, String> files) {
    for (final MapEntry<String, String> e in files.entries) {
      if (e.key.contains('..') || !e.key.endsWith('.json')) continue;
      _write(e.key, jsonDecode(e.value));
    }
  }

  void wipe() {
    if (root.existsSync()) {
      for (final FileSystemEntity e in root.listSync()) {
        e.deleteSync(recursive: true);
      }
    }
  }
}
