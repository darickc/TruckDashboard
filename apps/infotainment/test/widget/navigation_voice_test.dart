// The Navigation screen loads the spoken-directions voice the first time it
// is shown with directions on (ADR-0053), not only once a destination is set.
import 'package:f250_infotainment/audio/audio_state.dart';
import 'package:f250_infotainment/nav/route_state.dart';
import 'package:f250_infotainment/ui/app_scope.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';
import 'navigation_route_test.dart' show FakeRouteSource;

RouteView idle(FakeRouteSource src, {VoiceState? voice = const VoiceState(), RouteLink link = RouteLink.connected}) =>
    RouteView(
      link: link,
      guidance: Guidance(state: RouteState.idle, receivedAt: src.clock.now(), voice: voice),
    );

Future<(Harness, FakeRouteSource, SimulatedAudioSource)> start(
  WidgetTester tester,
  RouteView Function(FakeRouteSource) initial,
) async {
  final src = FakeRouteSource(const RouteView(link: RouteLink.connecting));
  src.value = initial(src);
  final audio = SimulatedAudioSource(autoRun: false);
  final h = await Harness.start(tester, route: src, audio: audio);
  return (h, src, audio);
}

void main() {
  setUpAll(loadTestAssets);

  testWidgets('asked for when Navigation is first shown, without a destination; not before', (tester) async {
    final (h, src, audio) = await start(tester, idle);
    expect(h.services.screens.value, AppScreen.home);
    expect(audio.voicePrepares, 0);

    await h.goTo(AppScreen.navigation);
    expect(audio.voicePrepares, 1);

    // Guidance keeps arriving: asked once while the screen shows.
    src.value = idle(src);
    await tester.pump();
    src.value = idle(src);
    await tester.pump();
    expect(audio.voicePrepares, 1);

    // Shown again: asked again (audio-manager and the gRPC source ignore it).
    await h.goTo(AppScreen.home);
    await h.goTo(AppScreen.navigation);
    expect(audio.voicePrepares, 2);
  });

  testWidgets('muted: not asked for, until directions are turned back on', (tester) async {
    final (h, src, audio) = await start(tester, (s) => idle(s, voice: const VoiceState(muted: true)));
    await h.goTo(AppScreen.navigation);
    expect(audio.voicePrepares, 0);

    src.value = idle(src);
    await tester.pump();
    expect(audio.voicePrepares, 1);
  });

  testWidgets('waits for navigation to say whether directions are on', (tester) async {
    final (h, src, audio) = await start(tester, (_) => const RouteView(link: RouteLink.connecting));
    await h.goTo(AppScreen.navigation);
    expect(audio.voicePrepares, 0);

    // A navigation that doesn't report its voice: nothing to go on.
    src.value = idle(src, voice: null);
    await tester.pump();
    expect(audio.voicePrepares, 0);

    // The link lost: what it last said isn't current.
    src.value = idle(src, link: RouteLink.lost);
    await tester.pump();
    expect(audio.voicePrepares, 0);

    src.value = idle(src);
    await tester.pump();
    expect(audio.voicePrepares, 1);
  });
}
