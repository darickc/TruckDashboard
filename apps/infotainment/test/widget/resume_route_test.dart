// After a restart with a route on (a gas stop), the dashboard offers to
// resume it (ADR-0054): on every screen, until resumed or dismissed.
import 'package:f250_infotainment/nav/route_state.dart';
import 'package:f250_infotainment/ui/app_scope.dart';
import 'package:f250_infotainment/ui/theme.dart';
import 'package:f250_infotainment/ui/widgets/resume_route_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import '../harness.dart';
import 'navigation_route_test.dart' show FakeRouteSource;

const elevator = LatLng(39.8103, -98.5559);

ResumeOffer offer({String name = 'Grain elevator', String detail = 'Smith Center', DateTime? setAt}) =>
    ResumeOffer(destination: elevator, name: name, detail: detail, setAt: setAt);

RouteView offered(FakeRouteSource src, ResumeOffer? o,
        {RouteState state = RouteState.idle, RouteLink link = RouteLink.connected}) =>
    RouteView(
      link: link,
      guidance: Guidance(
        state: state,
        receivedAt: src.clock.now(),
        destination: state == RouteState.idle ? null : elevator,
        resume: o,
      ),
    );

Future<(Harness, FakeRouteSource)> start(WidgetTester tester, RouteView Function(FakeRouteSource) initial) async {
  final src = FakeRouteSource(const RouteView(link: RouteLink.connecting));
  src.value = initial(src);
  final h = await Harness.start(tester, route: src);
  return (h, src);
}

Finder get bar => find.byKey(const ValueKey('resume-route'));

String textOfKey(String key) => (find.byKey(ValueKey(key)).evaluate().single.widget as Text).data!;

void main() {
  setUpAll(loadTestAssets);

  testWidgets('offered on Home at start; Resume sets it and opens Navigation', (tester) async {
    final (h, src) = await start(tester, (s) => offered(s, offer()));
    expect(h.services.screens.value, AppScreen.home);
    expect(bar, findsOneWidget);
    expect(textOfKey('resume-route-title'), 'Resume the route to Grain elevator?');
    expect(textOfKey('resume-route-detail'), startsWith('Smith Center'));

    // Inside the 800×480 screen, with touch targets of at least 60 px.
    final r = tester.getRect(bar);
    expect(r.left >= 0 && r.right <= 800 && r.bottom <= 480, isTrue, reason: '$r');
    for (final k in ['resume-route-go', 'resume-route-dismiss']) {
      final s = tester.getSize(find.byKey(ValueKey(k)));
      expect(s.width >= kMinTouch && s.height >= kMinTouch, isTrue, reason: '$k $s');
    }

    await tester.tap(find.byKey(const ValueKey('resume-route-go')));
    await tester.pump();
    expect(src.destinations, [elevator]);
    expect(src.names, ['Grain elevator']);
    expect(src.details, ['Smith Center']);
    expect(src.clears, 0);
    expect(h.services.screens.value, AppScreen.navigation);

    // Navigation routes it: the offer is gone.
    src.value = offered(src, null, state: RouteState.routing);
    await tester.pump();
    expect(bar, findsNothing);
  });

  testWidgets('shown on every screen; Dismiss clears it', (tester) async {
    final (h, src) = await start(tester, (s) => offered(s, offer(name: '', detail: '')));
    for (final screen in [AppScreen.gauges, AppScreen.media, AppScreen.navigation, AppScreen.settings]) {
      await h.goTo(screen);
      expect(bar, findsOneWidget, reason: '$screen');
    }
    expect(textOfKey('resume-route-title'), 'Resume the route to the point on the map?');
    expect(find.byKey(const ValueKey('resume-route-detail')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('resume-route-dismiss')));
    await tester.pump();
    expect(src.clears, 1);
    expect(src.destinations, isEmpty);
    src.value = offered(src, null);
    await tester.pump();
    expect(bar, findsNothing);
  });

  testWidgets('not offered without a live link, routing, or while a route is on', (tester) async {
    final (_, src) = await start(tester, (s) => offered(s, offer(), link: RouteLink.lost));
    expect(bar, findsNothing);
    for (final state in [RouteState.unavailable, RouteState.routing, RouteState.active]) {
      src.value = offered(src, offer(), state: state);
      await tester.pump();
      expect(bar, findsNothing, reason: '$state');
    }
    // Routing becomes available (the map stick): offered.
    src.value = offered(src, offer());
    await tester.pump();
    expect(bar, findsOneWidget);
  });

  test('"set at" is the time it was set, with the day when not today', () {
    final now = DateTime(2026, 11, 30, 15, 0);
    expect(resumeSetAt(DateTime(2026, 11, 30, 14, 14), now), 'set at 2:14 PM');
    expect(resumeSetAt(DateTime(2026, 11, 29, 9, 5), now), 'set Sun 9:05 AM');
    expect(resumeSetAt(null, now), '');
  });
}
