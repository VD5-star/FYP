import 'package:flutter_test/flutter_test.dart';
import 'package:psybot_games/reach/cameras.dart';
import 'package:psybot_games/reach/logic.dart';
import 'package:psybot_games/reach/pose_source.dart';

CameraChoice cam(String id, CameraFacing facing, int index) =>
    CameraChoice(id: id, facing: facing, index: index);

List<CameraChoice> get pair => <CameraChoice>[
  cam('back0', CameraFacing.back, 0),
  cam('front0', CameraFacing.front, 1),
];

void main() {
  group('choosing which camera watches you', () {
    test('the front camera is picked first when there is one', () {
      expect(preferredIndex(pair), 1);
      expect(pair[preferredIndex(pair)].facing, CameraFacing.front);
    });

    test('with no front camera the first one is used', () {
      final List<CameraChoice> backs = <CameraChoice>[
        cam('back0', CameraFacing.back, 0),
        cam('ext0', CameraFacing.external, 1),
      ];
      expect(preferredIndex(backs), 0);
    });

    test('an empty list asks for nothing', () {
      expect(preferredIndex(const <CameraChoice>[]), -1);
      expect(nextIndex(const <CameraChoice>[], 0), -1);
    });

    test('a front camera is mirrored and a back one is not', () {
      expect(cam('a', CameraFacing.front, 0).mirrored, isTrue);
      expect(cam('b', CameraFacing.back, 1).mirrored, isFalse);
      expect(cam('c', CameraFacing.external, 2).mirrored, isFalse);
    });

    test('cycling wraps back to the start', () {
      expect(nextIndex(pair, 0), 1);
      expect(nextIndex(pair, 1), 0);
    });

    test('cycling from nothing lands on the preferred one', () {
      expect(nextIndex(pair, -1), 1);
    });

    test('a remembered camera is found again by name', () {
      expect(resolveIndex(pair, 'back0'), 0);
      expect(resolveIndex(pair, 'front0'), 1);
    });

    test('a camera that is gone falls back to the preferred one', () {
      expect(resolveIndex(pair, 'unplugged'), 1);
      expect(resolveIndex(pair, null), 1);
    });

    test('two cameras facing the same way are numbered', () {
      final List<CameraChoice> twoBacks = <CameraChoice>[
        cam('back0', CameraFacing.back, 0),
        cam('back1', CameraFacing.back, 1),
        cam('front0', CameraFacing.front, 2),
      ];
      expect(labelFor(twoBacks, twoBacks[0]), 'back 1');
      expect(labelFor(twoBacks, twoBacks[1]), 'back 2');
      expect(labelFor(twoBacks, twoBacks[2]), 'front');
    });
  });

  group('the camera choice only shows when there is a choice', () {
    test('one camera means no choice', () {
      final ReachLogic logic = ReachLogic();
      logic.setCameras(<CameraChoice>[cam('only', CameraFacing.front, 0)], 0);
      expect(logic.hasCameraChoice, isFalse);
    });

    test('no camera at all means no choice', () {
      final ReachLogic logic = ReachLogic();
      logic.setCameras(const <CameraChoice>[], -1);
      expect(logic.hasCameraChoice, isFalse);
    });

    test('two cameras give a choice', () {
      final ReachLogic logic = ReachLogic();
      logic.setCameras(pair, 1);
      expect(logic.hasCameraChoice, isTrue);
    });

    test('the label says which camera is live', () {
      final ReachLogic logic = ReachLogic();
      logic.setCameras(pair, 1);
      expect(logic.cameraLabel, 'front');
      logic.setCameras(pair, 0);
      expect(logic.cameraLabel, 'back');
    });
  });

  group('pressing the button switches camera', () {
    test('it moves to the next camera and tells the source', () async {
      final ReachLogic logic = ReachLogic();
      logic.setCameras(pair, 1);
      final List<int> asked = <int>[];
      logic.onPickCamera = (int i) async {
        asked.add(i);
        return true;
      };
      await logic.cycleCamera();
      expect(asked, <int>[0]);
      expect(logic.cameraIndex, 0);
      expect(logic.cameraLabel, 'back');
    });

    test('a camera that refuses to open is not selected', () async {
      final ReachLogic logic = ReachLogic();
      logic.setCameras(pair, 1);
      logic.onPickCamera = (int i) async => false;
      await logic.cycleCamera();
      expect(logic.cameraIndex, 1);
      expect(logic.cameraLabel, 'front');
    });

    test('switching clears the tracker so no pose carries over', () async {
      final ReachLogic logic = ReachLogic();
      logic.setCameras(pair, 1);
      logic.onPickCamera = (int i) async => true;
      await logic.cycleCamera();
      expect(logic.tracker.points, isNull);
      expect(logic.tracker.torso, isNull);
    });

    test('with one camera pressing does nothing', () async {
      final ReachLogic logic = ReachLogic();
      logic.setCameras(<CameraChoice>[cam('only', CameraFacing.front, 0)], 0);
      var called = false;
      logic.onPickCamera = (int i) async {
        called = true;
        return true;
      };
      await logic.cycleCamera();
      expect(called, isFalse);
      expect(logic.cameraIndex, 0);
    });
  });

  group('a fake source answers the same questions', () {
    test('it reports the cameras it was given', () {
      final FakePoseSource source = FakePoseSource(cameras: pair);
      expect(source.cameras.length, 2);
      expect(source.cameraIndex, 1);
    });

    test('it accepts a real index and refuses a silly one', () async {
      final FakePoseSource source = FakePoseSource(cameras: pair);
      expect(await source.useCamera(0), isTrue);
      expect(source.cameraIndex, 0);
      expect(await source.useCamera(9), isFalse);
      expect(await source.useCamera(-1), isFalse);
      expect(source.cameraIndex, 0);
    });

    test('a source with no cameras has no selection', () {
      final FakePoseSource source = FakePoseSource();
      expect(source.cameras, isEmpty);
      expect(source.cameraIndex, -1);
    });

    test('an unsupported source refuses every camera', () async {
      final UnsupportedPoseSource source = UnsupportedPoseSource('no camera');
      expect(source.cameras, isEmpty);
      expect(source.cameraIndex, -1);
      expect(await source.useCamera(0), isFalse);
    });
  });
}
