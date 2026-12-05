import 'dart:io';

import 'package:flutter/material.dart';

import '../core/brain.dart';
import '../core/data.dart';
import '../core/llm.dart';
import '../core/store.dart';
import 'chat.dart';
import 'device.dart';
import 'onboarding.dart';
import 'face.dart';
import 'palette.dart';
import 'report.dart';

typedef LlmMaker = Llm Function(Profile p);

Llm ollamaFor(Profile p) => Ollama(server: p.server, model: p.model);

class Kago extends ChangeNotifier {
  Kago(this.store, {this.makeLlm = ollamaFor}) : profile = store.profile() {
    final Profile? p = profile;
    if (p != null) brain = Brain(llm: makeLlm(p), store: store, profile: p);
  }

  final Store store;
  final LlmMaker makeLlm;
  Profile? profile;
  Brain? brain;

  Palette get palette =>
      (profile?.dark ?? true) ? Palette.night : Palette.day;

  void welcome(Profile p, List<Contact> contacts) {
    store.saveProfile(p);
    store.saveContacts(contacts);
    profile = p;
    apply();
    brain = Brain(llm: makeLlm(p), store: store, profile: p)..start();
    notifyListeners();
  }

  void saveProfile() {
    final Profile? p = profile;
    final Brain? b = brain;
    if (p == null) return;
    store.saveProfile(p);
    apply();
    if (b != null) {
      b.profile = p;
      b.llm = makeLlm(p);
    }
    notifyListeners();
  }

  void wipe() {
    brain?.session = Session();
    store.wipe();
    profile = null;
    brain = null;
    notifyListeners();
  }

  void apply() {
    final Profile? p = profile;
    if (p == null) return;
    FaceWatch.instance.allowed = p.camera;
    Report.allow(p.crashReports);
  }

  void changed() => notifyListeners();
}

class KagoApp extends StatefulWidget {
  const KagoApp({super.key, this.kago});

  final Kago? kago;

  @override
  State<KagoApp> createState() => _KagoAppState();
}

class _KagoAppState extends State<KagoApp> {
  Kago? _kago;

  @override
  void initState() {
    super.initState();
    _kago = widget.kago;
    if (_kago == null) _boot();
  }

  Future<void> _boot() async {
    final String base = await Device.files() ?? Directory.systemTemp.path;
    final Kago k = Kago(Store(Directory('$base/kago')));
    k.apply();
    if (mounted) setState(() => _kago = k);
  }

  @override
  Widget build(BuildContext context) {
    final Kago? k = _kago;
    if (k == null) {
      return const ColoredBox(color: Color(0xFF0B0C0C));
    }
    return ListenableBuilder(
      listenable: k,
      builder: (BuildContext context, Widget? _) {
        final Palette p = k.palette;
        return Hue(
          palette: p,
          child: MaterialApp(
            title: 'PsyBot',
            debugShowCheckedModeBanner: false,
            theme: p.theme(),
            builder: (BuildContext c, Widget? child) =>
                Hue(palette: p, child: child ?? const SizedBox()),
            home: k.profile == null
                ? Onboarding(kago: k)
                : ChatScreen(kago: k),
          ),
        );
      },
    );
  }
}
