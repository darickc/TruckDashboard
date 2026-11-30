import 'package:f250_infotainment/cameras/camera_state.dart';
import 'package:f250_infotainment/cameras/simulated_camera_source.dart';
import 'package:f250_infotainment/core/settings.dart';
import 'package:f250_infotainment/ui/app_scope.dart';
import 'package:f250_infotainment/ui/widgets/tap_target.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_cameras.dart';
import '../harness.dart';

const rearLive = CameraView(
    camera: CameraId.rear, reason: CameraReason.cameraSwitch, feed: FeedState.live);

/// The camera area must cover where the compositor puts camera-manager's
/// window (agl/flutter/config.toml: x 0, y 44, 800×435, one row short of
/// the bottom; make agl-test checks that file against the same constants).
const cameraWindow = Rect.fromLTWH(0, 44, 800, 436);

/// The status bar, or the alert bar in its place: always above the window.
const topBar = Rect.fromLTWH(0, 0, 800, 44);

void main() {
  setUpAll(loadTestAssets);

  Rect rectOf(WidgetTester tester, String key) => tester.getRect(find.byKey(ValueKey(key)));

  void expectCameraMode(WidgetTester tester, String why) {
    expect(rectOf(tester, 'camera-area'), cameraWindow, reason: why);
    expect(find.byType(TapTarget), findsNothing, reason: '$why: nothing over the picture');
    expect(find.byKey(const ValueKey('camera-strip')), findsNothing, reason: '$why: no strip');
    expect(find.byKey(const ValueKey('nav-back')), findsNothing, reason: '$why: screen replaced');
    expect(tester.takeException(), isNull, reason: why);
  }

  testWidgets('a camera from the Cameras screen: starting, then live (simulated, no picture)',
      (tester) async {
    final h = await Harness.start(tester);
    await h.goTo(AppScreen.cameras);
    expect(find.text('SIMULATED: NO PICTURE'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cameras-open-rear')));
    await tester.pump();
    expectCameraMode(tester, 'starting');
    expect(h.textOf('camera-area-title'), 'Starting rear camera…');
    expect(find.text('REAR CAMERA'), findsOneWidget, reason: 'status bar chip');

    await tester.pump(const Duration(milliseconds: 700));
    expectCameraMode(tester, 'live');
    expect(h.textOf('camera-area-title'), 'SIMULATED: no camera picture');
  });

  testWidgets('camera mode comes up on any screen, as the switch would bring it', (tester) async {
    final h = await Harness.start(tester);
    await h.goTo(AppScreen.gauges);
    await h.services.cameras.move(SwitchMove.left);
    await tester.pump();
    expectCameraMode(tester, 'from gauges');
    expect(find.text('LEFT CAMERA'), findsOneWidget);

    // A tap anywhere closes, back to the screen the driver was on.
    await tester.tapAt(const Offset(700, 400));
    await tester.pump();
    expect(find.byKey(const ValueKey('camera-area')), findsNothing);
    expect(find.byKey(const ValueKey('screen-gauges')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-back')), findsOneWidget);
  });

  // Camera mode's camera chip is read whole (the camera on screen, or
  // REVERSE), with recording on and a scenario name: it was cut to "REA…"
  // beside the recording chip in the browser preview on 2026-11-14. The test
  // font draws every glyph as a square, far wider than the panel's, so this
  // holds even then; the recording chip beside the clock is checked with
  // real fonts in the preview.
  bool cut(WidgetTester tester, String key) {
    final f = find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(RichText));
    return tester.renderObject<RenderParagraph>(f).didExceedMaxLines;
  }

  testWidgets('camera mode: the status bar\'s camera chip is never cut', (tester) async {
    final cams = FakeCameras(up(rearLive, recording: SimulatedCameraSource.simulatedRecording));
    final h = await Harness.start(tester, cameras: cams);
    expect(h.services.store.source.scenario, isNotEmpty);
    for (final camera in CameraId.values) {
      for (final reason in [CameraReason.cameraSwitch, CameraReason.reverse]) {
        if (reason == CameraReason.reverse && camera != CameraId.rear) continue;
        cams.status = up(CameraView(camera: camera, reason: reason, feed: FeedState.live),
            recording: SimulatedCameraSource.simulatedRecording);
        await tester.pump();
        expect(cut(tester, 'camera-chip'), isFalse, reason: '$camera $reason');
        expect(find.byKey(const ValueKey('rec-chip')), findsOneWidget, reason: 'still shown');
        expect(tester.takeException(), isNull);
      }
    }
    // The link status stays on the panel's centre line.
    expect(tester.getCenter(find.byKey(const ValueKey('status-link'))).dx, closeTo(400, 1));
  });

  for (final at in [const Offset(5, 50), const Offset(400, 260), const Offset(795, 475)]) {
    testWidgets('a tap anywhere on the camera area closes it (the switch\'s press): $at', (tester) async {
      final cams = FakeCameras(up(rearLive));
      await Harness.start(tester, cameras: cams);
      await tester.tapAt(at);
      await tester.pump();
      expect(cams.moves, [SwitchMove.press]);
    });
  }

  testWidgets('an alert takes the status bar, above the camera; the area never moves',
      (tester) async {
    final h = await Harness.start(tester, scenario: 'link_loss', cameras: FakeCameras(up(rearLive)));
    await h.advance(const Duration(seconds: 5));
    expect(find.byKey(const ValueKey('alert-banner')), findsNothing);
    expectCameraMode(tester, 'no alert');

    await h.advance(const Duration(seconds: 95));
    expect(find.byKey(const ValueKey('alert-banner')), findsOneWidget);
    expect(h.textOf('alert-title'), 'Vehicle data lost');
    expect(rectOf(tester, 'alert-banner'), topBar);
    expect(rectOf(tester, 'alert-banner').overlaps(cameraWindow), isFalse);
    expectCameraMode(tester, 'with alert');
    // The simulated data stays marked by SIM.
    expect(find.text('SIM'), findsOneWidget);
  });

  testWidgets('an unavailable camera says why and to use the mirrors', (tester) async {
    final cams = SimulatedCameraSource(missing: {CameraId.left});
    final h = await Harness.start(tester, cameras: cams);
    await cams.move(SwitchMove.left);
    await tester.pump();
    expectCameraMode(tester, 'unavailable');
    expect(h.textOf('camera-area-title'), 'Left camera unavailable');
    expect(h.textOf('camera-area-detail'), 'no left camera (simulated). Use the mirrors. Tap to close.');
    // It isn't starting: no timer brings it live.
    await tester.pump(const Duration(seconds: 2));
    expect(h.textOf('camera-area-title'), 'Left camera unavailable');
  });

  testWidgets('a live real camera: the dashboard draws only what shows if the window is missing',
      (tester) async {
    final h = await Harness.start(tester, cameras: FakeCameras(up(rearLive)));
    expectCameraMode(tester, 'real live');
    expect(h.textOf('camera-area-title'), 'Rear camera is live');
    expect(h.textOf('camera-area-detail'), contains("If you can read this, it isn't showing"));
    final area = tester.widget<Container>(find.byKey(const ValueKey('camera-area')));
    expect(area.color, Colors.black);
  });

  testWidgets('the front camera opens from the Cameras screen', (tester) async {
    final h = await Harness.start(tester);
    await h.goTo(AppScreen.cameras);
    await tester.tap(find.byKey(const ValueKey('cameras-open-front')));
    await tester.pump();
    expectCameraMode(tester, 'front');
    expect(find.text('FRONT CAMERA'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1)); // the simulated start
  });

  testWidgets('reverse is marked as reverse', (tester) async {
    await Harness.start(tester,
        cameras: FakeCameras(up(const CameraView(
            camera: CameraId.rear,
            reason: CameraReason.reverse,
            feed: FeedState.live,
            reverse: ReverseStatus.engaged))));
    expect(find.text('REVERSE'), findsOneWidget);
  });

  testWidgets('without camera-manager the dashboard claims no camera', (tester) async {
    final cams = FakeCameras(up(rearLive));
    final h = await Harness.start(tester, cameras: cams);
    expectCameraMode(tester, 'connected');

    // The stream drops while a camera was up: the last view isn't shown as
    // current. camera-manager's window goes with camera-manager.
    cams.status = const CameraStatus(link: CameraLink.down, view: rearLive, detail: 'connection refused');
    await tester.pump();
    expect(find.byKey(const ValueKey('camera-area')), findsNothing);
    expect(find.text('CAMERAS OFFLINE'), findsOneWidget);
    await h.goTo(AppScreen.cameras);
    expect(find.textContaining("camera-manager isn't reachable: connection refused"), findsOneWidget);
    expect(find.byKey(const ValueKey('cameras-open-rear')), findsNothing);

    cams.status = const CameraStatus(link: CameraLink.connecting);
    await tester.pump();
    expect(find.text('CAMERAS OFFLINE'), findsNothing);
    expect(find.text('Connecting to camera-manager…'), findsOneWidget);
  });

  testWidgets('the Cameras screen reports reverse and the speed limit', (tester) async {
    final cams = FakeCameras(up(const CameraView(reverse: ReverseStatus.unknown, blockedBySpeed: true)));
    final h = await Harness.start(tester, cameras: cams);
    await h.goTo(AppScreen.cameras);
    expect(find.textContaining('Reverse signal unknown'), findsOneWidget);
    expect(find.textContaining('Hidden above the speed limit'), findsOneWidget);
    expect(find.text('CONNECTED'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final theme in DayNight.values) {
    testWidgets('camera mode lays out in every state, with and without an alert, ${theme.name}',
        (tester) async {
      final cams = FakeCameras(up(rearLive));
      final h = await Harness.start(tester, scenario: 'link_loss', theme: theme, cameras: cams);
      for (final alert in [false, true]) {
        if (alert) await h.advance(const Duration(seconds: 100));
        for (final camera in CameraId.values) {
          for (final feed in FeedState.values) {
            for (final reason in CameraReason.values) {
              cams.status = up(CameraView(
                  camera: camera,
                  reason: reason,
                  feed: feed,
                  feedDetail: feed == FeedState.unavailable
                      ? 'no frame within 5000 ms of starting; a long detail from the pipeline that '
                          'goes on and on to test the ellipsis on the 800 px screen'
                      : ''));
              await tester.pump();
              expectCameraMode(tester, '$camera $feed $reason alert=$alert');
            }
          }
        }
      }
    });
  }
}
