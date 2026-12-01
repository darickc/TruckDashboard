// The status bar's clock and Settings › Display follow the zone of the
// truck's position (ADR-0055).
import 'package:f250_infotainment/core/clock.dart';
import 'package:f250_infotainment/core/wall_clock.dart';
import 'package:f250_infotainment/nav/position_state.dart';
import 'package:f250_infotainment/ui/presentation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';
import '../unit/wall_clock_test.dart' show boise, chicago, withZone;
import 'display_test.dart' show openDisplay;
import 'navigation_screen_test.dart' show FakePositionSource;

void main() {
  setUpAll(loadTestAssets);

  String wall(LocalZone z) => formatClock(DateTime.now().toUtc().add(z.offset));

  testWidgets('the status bar clock is in the truck\'s zone', (tester) async {
    final pos = FakePositionSource(FakeMonotonicClock(), withZone(boise));
    final first = wall(boise);
    final h = await Harness.start(tester, position: pos);
    // Either side of a minute that may tick over meanwhile.
    expect(h.textOf('status-clock'), anyOf(first, wall(boise)));
    final before = wall(chicago);
    pos.value = withZone(chicago);
    await tester.pump();
    expect(h.textOf('status-clock'), anyOf(before, wall(chicago)));
    expect(h.services.wallClock.value, chicago);
  });

  testWidgets('Settings › Display names the zone', (tester) async {
    final pos = FakePositionSource(FakeMonotonicClock(), const PositionState(link: PositionLink.connecting));
    final h = await Harness.start(tester, position: pos);
    await openDisplay(tester, h);
    expect(h.textOf('display-time-zone'), 'Time zone: the head unit\'s (no GPS fix yet)');
    pos.value = withZone(boise);
    await tester.pump();
    expect(h.textOf('display-time-zone'), 'Time zone: America/Boise (MST) · GPS');
  });
}
