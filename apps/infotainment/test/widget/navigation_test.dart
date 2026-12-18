import 'package:f250_infotainment/core/power.dart';
import 'package:f250_infotainment/ui/app_scope.dart';
import 'package:f250_infotainment/ui/screens/home_screen.dart';
import 'package:f250_infotainment/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
  setUpAll(loadTestAssets);

  final back = find.byKey(const ValueKey('nav-back'));
  final home = find.byKey(const ValueKey('nav-home'));

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pump();
  }

  testWidgets('starts on Home: a button for every other screen, no Back', (tester) async {
    final h = await Harness.start(tester);
    expect(find.byKey(const ValueKey('screen-home')), findsOneWidget);
    expect(back, findsNothing);
    expect(home, findsNothing);
    // Recordings is opened from Cameras (ADR-0037), Diagnostics from
    // Settings, Tyres from Gauges (ADR-0057).
    expect(homeButtons.toSet(),
        AppScreen.values.toSet()
          ..remove(AppScreen.home)
          ..remove(AppScreen.recordings)
          ..remove(AppScreen.diagnostics)
          ..remove(AppScreen.tyres),
        reason: 'Home reaches every screen but Recordings, Diagnostics and Tyres');
    expect(homeButtons, contains(AppScreen.phones), reason: 'Phones has its own Home button');
    for (final screen in homeButtons) {
      final button = find.byKey(ValueKey('home-${screen.name}'));
      expect(button, findsOneWidget, reason: screen.name);
      final size = tester.getSize(button);
      // Large: three across and two down, far above the 60 px minimum.
      expect(size.width, greaterThan(200), reason: screen.name);
      expect(size.height, greaterThan(150), reason: screen.name);
    }
    expect(h.services.screens.value, AppScreen.home);
  });

  testWidgets('no row of screen buttons along the bottom', (tester) async {
    final h = await Harness.start(tester);
    for (final screen in homeButtons) {
      await h.goTo(screen);
      // nav-home too: opened from Home, Back already goes there.
      for (final other in AppScreen.values) {
        expect(find.byKey(ValueKey('nav-${other.name}')), findsNothing,
            reason: '${screen.name}: no nav-${other.name} button');
      }
      expect(find.byKey(const ValueKey('nav-power')), findsNothing);
    }
  });

  testWidgets('every Home button opens its screen, and Back returns to Home', (tester) async {
    final h = await Harness.start(tester);
    for (final screen in homeButtons) {
      await tapKey(tester, 'home-${screen.name}');
      expect(find.byKey(ValueKey('screen-${screen.name}')), findsOneWidget, reason: screen.name);
      expect(h.services.screens.value, screen);
      expect(back, findsOneWidget, reason: screen.name);
      expect(home, findsNothing, reason: '${screen.name}: Back already goes Home');
      await tester.tap(back);
      await tester.pump();
      expect(find.byKey(const ValueKey('screen-home')), findsOneWidget, reason: screen.name);
      expect(back, findsNothing);
    }
  });

  testWidgets('Back is a 60 px target at the very top left, in the status bar', (tester) async {
    final h = await Harness.start(tester);
    final clock = find.byKey(const ValueKey('status-clock'));
    for (final screen in homeButtons) {
      await h.goTo(screen);
      final r = tester.getRect(back);
      expect(r.left, 12, reason: '${screen.name}: the status bar\'s padding');
      expect(r.top, 0, reason: screen.name);
      expect(r.height, greaterThanOrEqualTo(kMinTouch), reason: screen.name);
      expect(r.width, greaterThanOrEqualTo(kMinTouch), reason: screen.name);
      expect(tester.getCenter(clock).dy, r.center.dy, reason: '${screen.name}: level with the clock');
      // Nothing between the status bar and the screen: no header row.
      final body = tester.getRect(find.byKey(ValueKey('screen-${screen.name}')));
      expect(body.top, kMinTouch + kGap, reason: screen.name);
    }
  });

  testWidgets('the status bar is the same height on Home and every screen', (tester) async {
    final h = await Harness.start(tester);
    final clock = find.byKey(const ValueKey('status-clock'));
    final onHome = tester.getRect(clock);
    expect(tester.getRect(find.byKey(const ValueKey('screen-home'))).top, kMinTouch + kGap);
    for (final screen in homeButtons) {
      await h.goTo(screen);
      expect(tester.getRect(clock), onHome, reason: '${screen.name}: the clock doesn\'t move');
    }
  });

  testWidgets('the link status is centred on the panel, with and without Back and Home',
      (tester) async {
    final h = await Harness.start(tester);
    final link = find.byKey(const ValueKey('status-link'));
    void expectCentred(String why) {
      expect(tester.getCenter(link).dx, closeTo(kScreenSize.width / 2, 0.5), reason: why);
      expect(tester.takeException(), isNull, reason: why);
    }

    expectCentred('Home');
    await h.goTo(AppScreen.settings);
    expectCentred('Back');
    h.services.screens.open(AppScreen.diagnostics);
    await tester.pump();
    expect(home, findsOneWidget);
    expectCentred('Back and Home');
  });

  testWidgets('a screen opened from another has Back to it and Home beside Back', (tester) async {
    final h = await Harness.start(tester);
    await tapKey(tester, 'home-settings');
    h.services.screens.open(AppScreen.diagnostics);
    await tester.pump();
    expect(find.byKey(const ValueKey('screen-diagnostics')), findsOneWidget);
    expect(back, findsOneWidget);
    expect(home, findsOneWidget);
    final b = tester.getRect(back), hm = tester.getRect(home);
    expect(hm.left, greaterThan(b.right), reason: 'Home is to the right of Back');
    expect(hm.top, b.top);
    expect(hm.height, greaterThanOrEqualTo(kMinTouch));

    // Back goes to the screen it came from, which then needs no Home.
    await tester.tap(back);
    await tester.pump();
    expect(find.byKey(const ValueKey('screen-settings')), findsOneWidget);
    expect(home, findsNothing);

    // Home goes straight Home.
    h.services.screens.open(AppScreen.gauges);
    await tester.pump();
    await tester.tap(home);
    await tester.pump();
    expect(find.byKey(const ValueKey('screen-home')), findsOneWidget);
    expect(h.services.screens.stack, [AppScreen.home]);
  });

  testWidgets('Diagnostics opens from Settings, whose Back returns there', (tester) async {
    final h = await Harness.start(tester);
    await tapKey(tester, 'home-settings');
    await tapKey(tester, 'settings-diagnostics');
    expect(find.byKey(const ValueKey('screen-diagnostics')), findsOneWidget);
    expect(h.services.screens.stack, [AppScreen.home, AppScreen.settings, AppScreen.diagnostics]);
    expect(home, findsOneWidget, reason: 'Back goes to Settings, so Home shows beside it');
    await tester.tap(back);
    await tester.pump();
    expect(find.byKey(const ValueKey('screen-settings')), findsOneWidget);
  });

  testWidgets('Diagnostics in Settings fits beside Restart and Power', (tester) async {
    final h = await Harness.start(tester, power: _AllowPowerOff());
    await h.goTo(AppScreen.settings);
    final diag = find.byKey(const ValueKey('settings-diagnostics'));
    final restart = tester.getRect(find.byKey(const ValueKey('settings-restart')));
    final r = tester.getRect(diag);
    expect(r.right, lessThan(restart.left), reason: 'left of Restart');
    expect(r.width, greaterThanOrEqualTo(kMinTouch));
    expect(r.height, greaterThanOrEqualTo(kMinTouch));
    final label = find.descendant(of: diag, matching: find.text('Diagnostics'));
    expect(label, findsOneWidget);
    // The test font draws every glyph as a square, so widths are checked
    // against the panel's font instead: on the bench Pi (DejaVu Sans Bold,
    // 16 px) "Diagnostics" is about 110 px and "Speakers", the widest
    // section, about 85 px. Beside worded Restart and Power both were scaled
    // down until Diagnostics was unreadable (bench Pi, 2026-11-14).
    expect(r.width, greaterThanOrEqualTo(145), reason: 'icon and word at full size');
    for (final section in ['display', 'cameras', 'speakers', 'system']) {
      expect(tester.getSize(find.byKey(ValueKey('settings-$section'))).width, greaterThanOrEqualTo(100),
          reason: '$section\'s word at full size');
    }
    expect(tester.takeException(), isNull);
    await tester.tap(diag);
    await tester.pump();
    expect(h.services.screens.value, AppScreen.diagnostics);
  });

  test('the history never cycles and always starts at Home', () {
    final s = ScreenHistory();
    expect(s.previous, isNull);
    s
      ..back()
      ..home();
    expect(s.stack, [AppScreen.home], reason: 'Back and Home on Home do nothing');
    s
      ..open(AppScreen.settings)
      ..open(AppScreen.diagnostics)
      ..open(AppScreen.gauges);
    expect(s.stack, [AppScreen.home, AppScreen.settings, AppScreen.diagnostics, AppScreen.gauges]);
    s.open(AppScreen.settings);
    expect(s.stack, [AppScreen.home, AppScreen.settings], reason: 'returns rather than stacks twice');
    s.open(AppScreen.settings);
    expect(s.stack, [AppScreen.home, AppScreen.settings], reason: 'the screen showing');
    s.open(AppScreen.home);
    expect(s.stack, [AppScreen.home]);
  });

  testWidgets('placeholders say they are not implemented', (tester) async {
    final h = await Harness.start(tester);
    // Media is implemented (6.1, media_test.dart).
    await h.goTo(AppScreen.media);
    expect(find.textContaining('not implemented yet'), findsNothing);
    // Navigation routes now (6.5.2); without the navigation service it says
    // routing is unavailable and why (navigation_route_test.dart).
    await h.goTo(AppScreen.navigation);
    expect(find.textContaining('not implemented yet'), findsNothing);
    expect(find.textContaining('Routing unavailable'), findsOneWidget);
    // Cameras is implemented (camera_mode_test.dart); it still says what it
    // isn't.
    await h.goTo(AppScreen.cameras);
    expect(find.textContaining('not implemented yet'), findsNothing);
    expect(find.textContaining('Not a safety system'), findsOneWidget);
  });

  testWidgets('scenario switch from Developer resets data', (tester) async {
    final h = await Harness.start(tester);
    await h.advance(const Duration(seconds: 10));
    expect(h.store['rpm']!.successes, greaterThan(0));
    await h.goTo(AppScreen.diagnostics);
    await tester.tap(find.byKey(const ValueKey('diag-developer')));
    await tester.pump();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('scenario-link_loss')), 80,
        scrollable: find.byType(Scrollable).last);
    await tester.ensureVisible(find.byKey(const ValueKey('scenario-link_loss')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('scenario-link_loss')));
    await tester.pump();
    expect(h.services.simulation!.current!.id, 'link_loss');
    expect(h.store['rpm']!.successes, 0);
  });

  testWidgets('status bar clock shows AM/PM', (tester) async {
    final h = await Harness.start(tester);
    expect(h.textOf('status-clock'), matches(RegExp(r'^(1[0-2]|[1-9]):[0-5]\d (AM|PM)$')));
  });
}

class _AllowPowerOff implements PowerControl {
  @override
  bool get canPowerOff => true;

  @override
  void powerOff() {}

  @override
  void restart() {}
}
