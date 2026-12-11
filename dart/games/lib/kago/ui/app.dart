import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../core/brain.dart';
import '../core/data.dart';
import '../core/llm.dart';
import '../core/local.dart';
import '../core/store.dart';
import 'home.dart';
import 'device.dart';
import 'onboarding.dart';
import 'face.dart';
import 'lock.dart';
import 'logo.dart';
import 'nudge.dart';
import 'palette.dart';
import 'ready.dart';
import 'report.dart';
import 'vault.dart';

typedef LlmMaker = Llm Function(Profile p);

Llm onDeviceFor(Profile p) => OnDevice(Weights.of(Profile.defaultModel));

class Kago extends ChangeNotifier {
  Kago(this.store, {this.makeLlm = onDeviceFor}) : profile = store.profile() {
    final Profile? p = profile;
    locked = p?.lock ?? false;
    if (p != null) {
      final Brain b = Brain(llm: makeLlm(p), store: store, profile: p);
      final Session? s = _recent(store);
      if (s != null) b.resume(s);
      brain = b;
    }
  }

  static Session? _recent(Store store) {
    Session? best;
    for (final Session s in store.sessions()) {
      final DateTime? at = s.last;
      if (at == null || !s.messages.any((Message m) => m.user)) continue;
      if (best == null || at.isAfter(best.last!)) best = s;
    }
    final DateTime? at = best?.last;
    if (at == null || DateTime.now().difference(at) > const Duration(hours: 2)) {
      return null;
    }
    return best;
  }

  final Store store;
  final LlmMaker makeLlm;
  Profile? profile;
  Brain? brain;
  bool locked = false;
  bool needsModel = false;
  final Weights weights = Weights.of(Profile.defaultModel);

  void modelReady() {
    needsModel = false;
    unawaited(Mind.instance.warm(weights));
    notifyListeners();
  }

  void modelMissing() {
    needsModel = true;
    notifyListeners();
  }

  void lock() {
    if (!(profile?.lock ?? false) || locked) return;
    locked = true;
    notifyListeners();
  }

  void unlock() {
    locked = false;
    notifyListeners();
  }

  Palette get palette => (profile?.dark ?? true) ? Palette.night : Palette.day;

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
    locked = false;
    Nudge.stopAll();
    profile = null;
    brain = null;
    notifyListeners();
  }

  void apply() {
    final Profile? p = profile;
    if (p == null) return;
    FaceWatch.instance.allowed = p.camera;
    Report.allow(p.crashReports);
    Nudge.daily(p.remindAt);
    unawaited(Nudge.schedule(p));
  }

  void reload() {
    brain?.close();
    final Profile? p = store.profile();
    profile = p;
    brain = p == null
        ? null
        : (Brain(llm: makeLlm(p), store: store, profile: p)..start());
    apply();
    notifyListeners();
  }

  void changed() => notifyListeners();
}

class KagoApp extends StatefulWidget {
  const KagoApp({super.key, this.kago});

  final Kago? kago;

  @override
  State<KagoApp> createState() => _KagoAppState();
}

class _KagoAppState extends State<KagoApp> with WidgetsBindingObserver {
  Kago? _kago;
  DateTime? _away;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _kago = widget.kago;
    if (_kago == null) _boot();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) {
      _away = DateTime.now();
    } else if (s == AppLifecycleState.resumed) {
      final DateTime? a = _away;
      _away = null;
      if (a != null && DateTime.now().difference(a).inSeconds >= 30) {
        _kago?.lock();
      }
    }
  }

  Future<void> _boot() async {
    final String base = await Device.files() ?? Directory.systemTemp.path;
    Mind.keepIn('$base/models');
    await Nudge.start();
    final Kago k = Kago(
      Store(Directory('$base/kago'), seal: await Vault.seal()),
    );
    k.apply();
    k.needsModel = !await Mind.instance.stored(k.weights);
    if (!k.needsModel) {
      unawaited(
        Mind.instance
            .load(k.weights, cachedOnly: true)
            .then<void>(
              (_) => Mind.instance.warm(k.weights),
              onError: (Object e, StackTrace st) {
                Report.error(e, st, where: 'model wake');
              },
            ),
      );
    }
    if (mounted) setState(() => _kago = k);
  }

  @override
  Widget build(BuildContext context) {
    final Kago? k = _kago;
    if (k == null) {
      return const ColoredBox(
        color: logoGround,
        child: Center(child: Logo(size: 140)),
      );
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
            builder: (BuildContext c, Widget? child) => Hue(
              palette: p,
              child: Stack(
                children: <Widget>[
                  child ?? const SizedBox(),
                  if (k.locked && k.profile != null)
                    Positioned.fill(child: LockScreen(kago: k)),
                ],
              ),
            ),
            home: k.needsModel
                ? GettingReady(weights: k.weights, onDone: k.modelReady)
                : k.profile == null
                ? Onboarding(kago: k)
                : HomeScreen(kago: k),
          ),
        );
      },
    );
  }
}
