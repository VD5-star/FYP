import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:psybot_games/kago/ui/logo.dart';

Future<void> _save(String path, int px, LogoPainter p) async {
  final ui.PictureRecorder r = ui.PictureRecorder();
  p.paint(ui.Canvas(r), ui.Size(px.toDouble(), px.toDouble()));
  final ui.Image img = await r.endRecording().toImage(px, px);
  final ByteDataPng? png = await _png(img);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(png!.bytes);
}

class ByteDataPng {
  ByteDataPng(this.bytes);
  final List<int> bytes;
}

Future<ByteDataPng?> _png(ui.Image img) async {
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  return data == null ? null : ByteDataPng(data.buffer.asUint8List());
}

void main() {
  test('render logo files', () async {
    await _save('assets/brand/logo.png', 1024, const LogoPainter());
    await _save('assets/brand/icon.png', 1024, const LogoPainter(ground: true, inset: 0.06));
    await _save('assets/brand/icon_fg.png', 1024, const LogoPainter(inset: 0.2));
    await _save('assets/brand/splash.png', 1152, const LogoPainter(inset: 0.18));
  });
}
