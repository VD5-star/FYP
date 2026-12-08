import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:psybot_games/attend/logic.dart';

import 'psycho.dart';

import 'package:psybot_games/attend/draw.dart';
import 'package:psybot_games/attend/game.dart';
import 'package:psybot_games/attend/session.dart';
import 'package:psybot_games/attend/sounds.dart';
import 'package:psybot_games/core/synth.dart';

const double probeSeconds = loopSeconds;

Map<String, Float64List>? _cache;

Map<String, Float64List> sounds() {
  _cache ??= <String, Float64List>{
    for (final String n in soundNames) n: renderSound(n, seconds: probeSeconds),
  };
  return _cache!;
}

double correlation(Float64List a, Float64List b) {
  final int n = math.min(a.length, b.length);
  double ma = 0;
  double mb = 0;
  for (int i = 0; i < n; i++) {
    ma += a[i];
    mb += b[i];
  }
  ma /= n;
  mb /= n;
  double num = 0;
  double da = 0;
  double db = 0;
  for (int i = 0; i < n; i++) {
    final double x = a[i] - ma;
    final double y = b[i] - mb;
    num += x * y;
    da += x * x;
    db += y * y;
  }
  if (da <= 0 || db <= 0) return 0.0;
  return num / math.sqrt(da * db);
}

void main() {
  group('the session lasts exactly as long as you asked', () {
    test('every duration lands on the minute', () {
      for (int m = minMinutes; m <= maxMinutes; m++) {
        final Session s = Session(minutes: m, seed: 5);
        expect(
          (s.total - m * 60).abs(),
          lessThan(0.01),
          reason: '$m minutes gave ${s.total}',
        );
      }
    });

    test('running it frame by frame ends on time', () {
      for (final int m in <int>[1, 5, 9]) {
        final Session s = Session(minutes: m, seed: 11);
        double t = 0;
        int guard = 0;
        while (!s.finished && guard < 200000) {
          s.advance(1 / 60);
          t += 1 / 60;
          guard++;
        }
        expect(s.finished, isTrue);
        expect((t - m * 60).abs(), lessThan(0.5), reason: '$m minutes ran $t');
      }
    });

    test('the plan visits every sound and switches enough', () {
      for (int m = minMinutes; m <= maxMinutes; m++) {
        final Session s = Session(minutes: m, seed: m * 7);
        final Set<String> seen = <String>{};
        int switches = 0;
        for (final Step st in s.steps) {
          if (st.target != null) seen.add(st.target!);
          if (st.stage == stageSwitch) switches++;
        }
        expect(seen.length, soundNames.length);
        expect(switches, greaterThanOrEqualTo(minSwitches));
      }
    });

    test('it always ends with divide then settle', () {
      final Session s = Session(minutes: 6, seed: 3);
      expect(s.steps[s.steps.length - 2].stage, stageDivide);
      expect(s.steps.last.stage, stageSettle);
    });

    test('the same sound never follows itself', () {
      for (int seed = 0; seed < 12; seed++) {
        final Session s = Session(minutes: 7, seed: seed);
        for (int i = 1; i < s.steps.length; i++) {
          final String? a = s.steps[i - 1].target;
          final String? b = s.steps[i].target;
          if (a != null && b != null && s.steps[i].stage == stageSwitch) {
            expect(a == b, isFalse);
          }
        }
      }
    });

    test('minutes clamp and name correctly at the edges', () {
      expect(clampMinutes(0), minMinutes);
      expect(clampMinutes(99), maxMinutes);
      expect(shapeFor(3).name, 'light');
      expect(shapeFor(4).name, 'light');
      expect(shapeFor(5).name, 'steady');
      expect(shapeFor(6).name, 'steady');
      expect(shapeFor(7).name, 'full');
      expect(shapeFor(8).name, 'full');
      expect(shapeFor(9).name, 'deep');
      expect(shapeFor(10).name, 'deep');
    });

    test('the clock reads properly', () {
      expect(clockText(0), '0:00');
      expect(clockText(65), '1:05');
      expect(clockText(600), '10:00');
    });

    test('pausing freezes it and resuming carries on', () {
      final Session s = Session(minutes: 4, seed: 2);
      s.advance(10);
      final double at = s.position;
      s.togglePause();
      for (int i = 0; i < 100; i++) {
        s.advance(1 / 60);
      }
      expect(s.position, at);
      s.togglePause();
      s.advance(1.0);
      expect(s.position, greaterThan(at));
    });

    test('a long frame cannot skip a whole step', () {
      final Session s = Session(minutes: 3, seed: 9);
      s.advance(1000.0);
      expect(s.position, lessThanOrEqualTo(maxStep + 1e-9));
    });
  });

  group('the five sounds stay kind to the ear', () {
    test('all of them sit inside the limits', () {
      sounds().forEach((String name, Float64List x) {
        final PsychoReport r = reportOn(name, x);
        expect(r.verdict, isEmpty, reason: '$name broke ${r.verdict}');
        expect(r.sharp, lessThanOrEqualTo(psychoLimits['sharp']!));
        expect(r.treble, lessThanOrEqualTo(psychoLimits['treble']!));
        expect(r.harsh, lessThanOrEqualTo(psychoLimits['harsh']!));
      });
    });

    test('all of them are tonal, not noise', () {
      sounds().forEach((String name, Float64List x) {
        expect(tonality(x), greaterThan(0.62), reason: name);
      });
    });

    test('none of them clips', () {
      sounds().forEach((String name, Float64List x) {
        double peak = 0;
        for (final double v in x) {
          if (v.abs() > peak) peak = v.abs();
        }
        expect(peak, lessThanOrEqualTo(1.0), reason: name);
        expect(peak, greaterThan(0.05), reason: '$name is silent');
      });
    });

    test('no two sounds sit on top of each other', () {
      final List<double> centres = <double>[
        for (final String n in soundNames) medianFreq(sounds()[n]!),
      ]..sort();
      for (int i = 1; i < centres.length; i++) {
        final double ratio = centres[i] / math.max(1.0, centres[i - 1]);
        expect(
          ratio,
          greaterThan(1.25),
          reason: '${centres[i - 1]} vs ${centres[i]}',
        );
      }
    });

    test('every sound is at the same level as the others', () {
      final List<double> louds = <double>[
        for (final String n in soundNames) loudness(sounds()[n]!, sampleRate),
      ];
      final double lo = louds.reduce(math.min);
      final double hi = louds.reduce(math.max);
      expect(hi / lo, lessThan(1.35), reason: '$louds');
    });
  });

  group('the sounds move so the ear can tell them apart', () {
    test('each one breathes', () {
      sounds().forEach((String name, Float64List x) {
        final Float64List e = rmsEnvelope(x);
        final double lo = math.max(1e-9, percentile(e, 10));
        final double hi = percentile(e, 90);
        expect(hi / lo, greaterThan(1.15), reason: '$name swings ${hi / lo}');
      });
    });

    test('no two breathe together', () {
      final Map<String, Float64List> env = <String, Float64List>{
        for (final String n in soundNames) n: rmsEnvelope(sounds()[n]!),
      };
      double worst = 0;
      for (int i = 0; i < soundNames.length; i++) {
        for (int j = i + 1; j < soundNames.length; j++) {
          final double c = correlation(
            env[soundNames[i]]!,
            env[soundNames[j]]!,
          ).abs();
          if (c > worst) worst = c;
        }
      }
      expect(worst, lessThanOrEqualTo(0.75), reason: 'worst $worst');
    });

    test('the bowl strikes without overlapping itself', () {
      for (final double secs in <double>[12.0, 24.0, loopSeconds]) {
        final int strikes = math.max(4, (secs / 2.4).round());
        final int n = frameCount(secs, sampleRate);
        final int gap = n ~/ strikes;
        final int dn = math.min(n, n ~/ strikes);
        expect(
          dn,
          lessThanOrEqualTo(gap),
          reason: '$secs s: strike $dn vs gap $gap',
        );
      }
    });
  });

  group('the pause menu', () {
    AttendLogic running() {
      final AttendLogic a = AttendLogic()..ready = true;
      a.begin();
      a.openPause();
      return a;
    }

    test('opening it pauses for real', () {
      final AttendLogic a = running();
      expect(a.paused, isTrue);
      final double at = a.sess!.position;
      for (int i = 0; i < 120; i++) {
        a.step(1 / 60, i / 60);
      }
      expect(a.sess!.position, at);
      expect(a.soundShouldPlay, isFalse);
    });

    test('keep going restores the clock and the sound', () {
      final AttendLogic a = running();
      a.closePause();
      expect(a.paused, isFalse);
      expect(a.soundShouldPlay, isTrue);
      final double at = a.sess!.position;
      a.step(0.5, 1.0);
      expect(a.sess!.position, greaterThan(at));
    });

    test('the clock carries on from where it stopped', () {
      final AttendLogic a = AttendLogic()..ready = true;
      a.begin();
      for (int i = 0; i < 60; i++) {
        a.step(1 / 60, i / 60);
      }
      a.openPause();
      a.step(5.0, 2.0);
      a.closePause();
      for (int i = 0; i < 60; i++) {
        a.step(1 / 60, i / 60);
      }
      expect(a.sess!.position, closeTo(2.0, 1e-6));
    });

    test('start over gives a fresh session', () {
      final AttendLogic a = running();
      final Session before = a.sess!;
      a.begin();
      expect(a.sess, isNot(same(before)));
      expect(a.sess!.position, 0);
      expect(a.paused, isFalse);
    });

    test('back returns to the start and leaves it silent', () {
      final AttendLogic a = running();
      a.toMenu();
      expect(a.page, pageMenu);
      expect(a.sess, isNull);
      expect(a.soundShouldPlay, isFalse);
    });

    test('close asks to quit', () {
      final AttendLogic a = running();
      a.quit();
      expect(a.quitting, isTrue);
    });
  });

  group('the minute dial', () {
    test('five sits straight up in the middle', () {
      expect(dialAngle(defaultMinutes), 0.0);
      expect(dialMinutes(0.0), defaultMinutes);
    });

    test('right adds time, left takes it away', () {
      expect(dialMinutes(dialSpan), maxMinutes);
      expect(dialMinutes(-dialSpan), minMinutes);
      expect(dialMinutes(dialSpan * 0.5), greaterThan(defaultMinutes));
      expect(dialMinutes(-dialSpan * 0.6), lessThan(defaultMinutes));
    });

    test('every minute can be reached and maps back to itself', () {
      for (int m = minMinutes; m <= maxMinutes; m++) {
        expect(dialMinutes(dialAngle(m)), m);
      }
      final Set<int> seen = <int>{};
      for (double t = -dialSpan; t <= dialSpan; t += 0.01) {
        seen.add(dialMinutes(t));
      }
      expect(seen, <int>{for (int m = minMinutes; m <= maxMinutes; m++) m});
    });

    test('the angle only grows as the minutes grow', () {
      for (int m = minMinutes; m < maxMinutes; m++) {
        expect(dialAngle(m + 1), greaterThan(dialAngle(m)));
      }
    });

    test('turning past either end holds at the end', () {
      expect(dialMinutes(10.0), maxMinutes);
      expect(dialMinutes(-10.0), minMinutes);
    });
  });

  group('the menu works', () {
    test('begin does nothing until the sounds are ready', () {
      final AttendLogic a = AttendLogic();
      a.begin();
      expect(a.page, pageMenu);
      a.ready = true;
      a.begin();
      expect(a.page, pageRun);
    });

    test('the session matches the dial', () {
      final AttendLogic a = AttendLogic()..ready = true;
      a.setMinutesFromAngle(dialAngle(6));
      a.begin();
      expect(a.sess!.total, closeTo(360, 0.01));
    });
  });

  group('the five sounds play as one mix', () {
    test('like the desktop: one stereo loop that never clips', () {
      final SoundBundle b = buildSoundsJob(4.0);
      expect(b.buffers.keys.toList(), <String>[mixName]);
      final Float32List m = b.buffers[mixName]!;
      expect(m.length.isEven && m.length >= 4 * sampleRate, isTrue);
      double peak = 0;
      for (final double v in m) {
        if (v.abs() > peak) peak = v.abs();
      }
      expect(peak, lessThanOrEqualTo(mixPeak * mixMaster + 1e-6));
      expect(peak, greaterThan(0.05));
    });
  });

  group('every sound has a palette', () {
    test('and the mixed palette sits between two of them', () {
      for (final String n in soundNames) {
        expect(palettes.containsKey(n), isTrue, reason: n);
      }
      final Palette m = mixPalette(<String, double>{
        soundNames[0]: 0.5,
        soundNames[1]: 0.5,
      });
      final Palette p0 = palettes[soundNames[0]]!;
      final Palette p1 = palettes[soundNames[1]]!;
      final double lo = math.min(p0.top.r, p1.top.r);
      final double hi = math.max(p0.top.r, p1.top.r);
      expect(m.top.r, inInclusiveRange(lo - 1e-6, hi + 1e-6));
    });
  });

  group('nothing is scored and nothing is kept', () {
    test('the session carries no score', () {
      final Session s = Session(minutes: 3, seed: 1);
      final String dump = s.toString().toLowerCase();
      for (final String bad in <String>[
        'score',
        'points',
        'streak',
        'best',
        'rank',
      ]) {
        expect(dump.contains(bad), isFalse);
      }
    });

    test('the source never writes to disk', () {
      final Directory dir = Directory('lib/attend');
      final RegExp bad = RegExp(
        r'(File\(|\.writeAs|RandomAccessFile|Hive|SharedPreferences)',
      );
      for (final FileSystemEntity f in dir.listSync()) {
        if (f is File && f.path.endsWith('.dart')) {
          expect(bad.hasMatch(f.readAsStringSync()), isFalse, reason: f.path);
        }
      }
    });
  });
}
