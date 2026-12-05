import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:mood_engine/mood_engine.dart';
import 'package:onnxruntime/onnxruntime.dart';

import '../../reach/mlkit_pose.dart' show formatOf, rotationOf;
import '../../reach/view.dart' show turnFor;

const String emotionModel = 'assets/models/emotion.onnx';
const String emotionHead = 'assets/models/face_head.json';

class FaceWatch {
  FaceWatch._();

  static final FaceWatch instance = FaceWatch._();

  final FaceReader reader = FaceReader(neutralWeight: 1);
  Head? _head;
  CameraController? _camera;
  CameraDescription? _desc;
  FaceDetector? _detector;
  OrtSession? _session;
  String _input = '';
  bool _busy = false;
  bool _starting = false;
  DateTime _last = DateTime(2000);
  Duration every = const Duration(seconds: 1);

  bool get running => _camera != null;

  bool allowed = true;

  String get note => allowed ? reader.reading?.note ?? '' : '';

  Future<void> start() async {
    if (!allowed || running || _starting || !(Platform.isAndroid || Platform.isIOS)) {
      return;
    }
    _starting = true;
    try {
      final List<CameraDescription> all = await availableCameras();
      final List<CameraDescription> front = all
          .where(
            (CameraDescription c) =>
                c.lensDirection == CameraLensDirection.front,
          )
          .toList();
      if (front.isEmpty) return;
      await _load();
      _detector ??= FaceDetector(
        options: FaceDetectorOptions(performanceMode: FaceDetectorMode.fast),
      );
      final CameraController c = CameraController(
        front.first,
        ResolutionPreset.medium,
        fps: 15,
        enableAudio: false,
        imageFormatGroup: Platform.isIOS
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.nv21,
      );
      await c.initialize();
      _desc = front.first;
      _camera = c;
      reader.clear();
      await c.startImageStream(_onImage);
    } catch (_) {
      await stop();
    } finally {
      _starting = false;
    }
  }

  Future<void> stop() async {
    final CameraController? c = _camera;
    _camera = null;
    if (c == null) return;
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
    } catch (_) {}
    await c.dispose();
  }

  Future<void> _load() async {
    if (_session != null) return;
    OrtEnv.instance.init();
    final ByteData raw = await rootBundle.load(emotionModel);
    _session = OrtSession.fromBuffer(
      raw.buffer.asUint8List(),
      OrtSessionOptions(),
    );
    _input = _session!.inputNames.first;
    _head = Head.fromJson(
      (jsonDecode(await rootBundle.loadString(emotionHead))
          as Map<String, Object?>),
    );
  }

  void _onImage(CameraImage image) {
    final DateTime now = DateTime.now();
    if (_busy || now.difference(_last) < every) return;
    _busy = true;
    _last = now;
    _process(image, now).whenComplete(() => _busy = false);
  }

  Future<void> _process(CameraImage image, DateTime now) async {
    final CameraController? c = _camera;
    final CameraDescription? d = _desc;
    final FaceDetector? det = _detector;
    final OrtSession? s = _session;
    if (c == null || d == null || det == null || s == null) return;
    final int turn = turnFor(
      d.sensorOrientation,
      c.value.deviceOrientation.index * 90,
      front: true,
    );
    final Uint8List bytes = _bytesOf(image);
    if (bytes.isEmpty) return;
    final List<Face> faces = await det.processImage(
      InputImage.fromBytes(
        bytes: bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotationOf(turn),
          format: formatOf(image),
          bytesPerRow: image.planes.first.bytesPerRow,
        ),
      ),
    );
    if (faces.isEmpty) return;
    faces.sort(
      (Face a, Face b) => b.boundingBox.width.compareTo(a.boundingBox.width),
    );
    final Face f = faces.first;
    final Float32List? x = faceTensor(
      image: image,
      bytes: bytes,
      box: f.boundingBox,
      turn: turn,
    );
    if (x == null) return;
    final OrtValueTensor t = OrtValueTensor.createTensorWithDataList(x, <int>[
      1,
      3,
      imageSize,
      imageSize,
    ]);
    final OrtRunOptions ro = OrtRunOptions();
    final List<OrtValue?> out = s.run(ro, <String, OrtValue>{_input: t});
    final Object? v = out.first?.value;
    t.release();
    ro.release();
    for (final OrtValue? o in out) {
      o?.release();
    }
    if (v is! List || v.isEmpty || v.first is! List) return;
    final List<double> logits = <double>[
      for (final Object? n in v.first as List) (n as num).toDouble(),
    ];
    final Head? h = _head;
    reader.add(
      h == null ? softmax(logits) : h.apply(logits),
      at: now,
      faceSize: f.boundingBox.width,
      turn: f.headEulerAngleY ?? 0,
    );
  }

  Uint8List _bytesOf(CameraImage image) {
    if (image.planes.length == 1) return image.planes.first.bytes;
    final BytesBuilder b = BytesBuilder(copy: false);
    for (final Plane p in image.planes) {
      b.add(p.bytes);
    }
    return b.toBytes();
  }
}

List<int> sensorPoint(double u, double v, int w, int h, int turn) {
  switch (turn % 360) {
    case 90:
      return <int>[v.round(), h - 1 - u.round()];
    case 180:
      return <int>[w - 1 - u.round(), h - 1 - v.round()];
    case 270:
      return <int>[w - 1 - v.round(), u.round()];
    default:
      return <int>[u.round(), v.round()];
  }
}

Float32List? faceTensor({
  required CameraImage image,
  required Uint8List bytes,
  required Rect box,
  required int turn,
  double margin = 0.2,
}) {
  final int w = image.width;
  final int h = image.height;
  final bool bgra = image.format.group == ImageFormatGroup.bgra8888;
  final int row = image.planes.first.bytesPerRow;
  final bool sideways = turn % 180 != 0;
  final double uw = sideways ? h.toDouble() : w.toDouble();
  final double uh = sideways ? w.toDouble() : h.toDouble();
  final double mx = box.width * margin;
  final double my = box.height * margin;
  final double x0 = (box.left - mx).clamp(0, uw - 1);
  final double y0 = (box.top - my).clamp(0, uh - 1);
  final double x1 = (box.right + mx).clamp(0, uw - 1);
  final double y1 = (box.bottom + my).clamp(0, uh - 1);
  if (x1 - x0 < 8 || y1 - y0 < 8) return null;
  final int plane = row * h;
  final Float32List out = Float32List(3 * imageSize * imageSize);
  const int area = imageSize * imageSize;
  for (int j = 0; j < imageSize; j++) {
    final double v = y0 + (y1 - y0) * (j + 0.5) / imageSize;
    for (int i = 0; i < imageSize; i++) {
      final double u = x0 + (x1 - x0) * (i + 0.5) / imageSize;
      final List<int> p = sensorPoint(u, v, w, h, turn);
      final int x = p[0].clamp(0, w - 1);
      final int y = p[1].clamp(0, h - 1);
      double r;
      double g;
      double b;
      if (bgra) {
        final int k = y * row + x * 4;
        if (k + 2 >= bytes.length) return null;
        b = bytes[k].toDouble();
        g = bytes[k + 1].toDouble();
        r = bytes[k + 2].toDouble();
      } else {
        final int yi = y * row + x;
        final int ci = plane + (y >> 1) * row + (x & ~1);
        if (ci + 1 >= bytes.length) return null;
        final double yy = bytes[yi].toDouble();
        final double vv = bytes[ci] - 128.0;
        final double uu = bytes[ci + 1] - 128.0;
        r = yy + 1.402 * vv;
        g = yy - 0.344136 * uu - 0.714136 * vv;
        b = yy + 1.772 * uu;
      }
      final int o = j * imageSize + i;
      out[o] = ((r.clamp(0, 255) / 255) - imageMean[0]) / imageStd[0];
      out[area + o] = ((g.clamp(0, 255) / 255) - imageMean[1]) / imageStd[1];
      out[2 * area + o] =
          ((b.clamp(0, 255) / 255) - imageMean[2]) / imageStd[2];
    }
  }
  return out;
}
