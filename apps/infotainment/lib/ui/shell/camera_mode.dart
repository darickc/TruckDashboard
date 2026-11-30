import 'package:flutter/material.dart';

import '../../cameras/camera_state.dart';
import '../app_scope.dart';
import '../theme.dart';

/// The dashboard while camera-manager shows a camera (ADR-0009). The layout
/// is fixed so it lines up with the compositor's activation area
/// (agl/flutter/config.toml: x 0, y 44, 800×435; the dashboard's camera
/// area is one row taller, to the screen's bottom):
///
///   0–44, full width    the status bar (with the camera chip and the
///                       recording chip), or the alert bar while an alert is
///                       active: alerts stay above the camera, never under it
///   44–480, full width  [CameraArea]: camera-manager's window covers it
///                       while live (a 16:9 picture at 773×435, the whole
///                       frame: waylandsink keeps the aspect ratio and adds
///                       bars, never crops)
///
/// No buttons (owner, 2026-11-29: the biggest picture, all of it). A tap
/// anywhere closes the camera: camera-manager reads the touchscreen itself
/// (services/camera-manager/src/touch.rs), since its window takes no input,
/// and the area here closes it too when there is no picture over it. The
/// camera switch still changes cameras. The dashboard draws nothing over
/// the picture and never claims a picture it can't confirm: it only shows
/// what camera-manager reports.

/// The area under camera-manager's window: what the driver sees when there
/// is no picture. A tap on it closes the camera, as a tap on the picture
/// does.
class CameraArea extends StatelessWidget {
  const CameraArea({super.key, required this.view, required this.simulated});

  final CameraView view;
  final bool simulated;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final name = cameraName(view.camera!);
    final (IconData icon, Color color, String title, String detail) = switch (view.feed) {
      FeedState.live when simulated => (
          Icons.videocam_outlined,
          p.simulated,
          'SIMULATED: no camera picture',
          '$name would be live here. The preview has no camera-manager.'
        ),
      // camera-manager's window covers this; it shows only if the window
      // isn't there.
      FeedState.live => (
          Icons.videocam_outlined,
          p.textDim,
          '$name is live',
          'The picture should cover this area. If you can read this, it isn\'t showing.'
        ),
      FeedState.unavailable => (
          Icons.videocam_off_rounded,
          p.critical,
          '$name unavailable',
          view.feedDetail.isEmpty
              ? 'Use the mirrors. Tap to close.'
              : '${view.feedDetail}. Use the mirrors. Tap to close.'
        ),
      FeedState.starting || null => (
          Icons.hourglass_top_rounded,
          p.textDim,
          'Starting ${name.toLowerCase()}…',
          'Use the mirrors until the picture shows. Tap to close.'
        ),
    };
    final cameras = AppScope.of(context).cameras;
    return GestureDetector(
      key: const ValueKey('camera-area-tap'),
      behavior: HitTestBehavior.opaque,
      onTap: () => cameras.move(SwitchMove.press).ignore(),
      child: Container(
        key: const ValueKey('camera-area'),
        color: Colors.black,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 48, color: color),
          const SizedBox(height: 8),
          Text(title,
              key: const ValueKey('camera-area-title'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: color)),
          const SizedBox(height: 6),
          Text(detail,
              key: const ValueKey('camera-area-detail'),
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, color: Color(0xFFB8BEC6))),
        ]),
      ),
    );
  }
}
