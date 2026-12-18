import 'package:f250_infotainment/model/units.dart';
import 'package:f250_infotainment/tpms/tpms_state.dart';
import 'package:f250_infotainment/ui/app_scope.dart';
import 'package:f250_infotainment/ui/banner_alerts.dart';
import 'package:f250_infotainment/ui/theme.dart';
import 'package:f250_infotainment/telemetry/warnings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

const kpaPerPsi = 6.894757;

/// A TPMS source whose view the test sets.
class FixedTpmsSource implements TpmsSource {
  FixedTpmsSource(TpmsView v) : _view = ValueNotifier(v);
  final ValueNotifier<TpmsView> _view;
  final calls = <String>[];

  set value(TpmsView v) => _view.value = v;

  @override
  ValueListenable<TpmsView> get view => _view;
  @override
  void start() {}
  @override
  void stop() {}
  @override
  Future<String?> bind(TyrePosition position, String sensorId) async {
    calls.add('bind ${position.name} $sensorId');
    return null;
  }

  @override
  Future<String?> setTrailerHitched(bool hitched) async {
    calls.add('trailer $hitched');
    return null;
  }
}

Tyre tyre(TyrePosition p, double psi, TyreState state, {Duration age = const Duration(seconds: 20)}) => Tyre(
  position: p,
  sensorId: '30:5D:BE:00:00:0${p.index + 1}',
  reading: TyreReading(pressureKpa: psi * kpaPerPsi, temperatureC: 25, age: age, family: 'ITPMS (K)'),
  state: state,
  targetKpa: 60 * kpaPerPsi,
);

TpmsView view({List<Tyre>? tyres, List<TpmsAlert> alerts = const [], bool hitched = true}) => TpmsView(
  link: TpmsLink.connected,
  available: true,
  trailerHitched: hitched,
  exampleLimits: true,
  tyres:
      tyres ??
      [
        for (final p in TyrePosition.values)
          tyre(p, p.isTrailer ? 50 : 60, TyreState.ok),
      ],
  alerts: alerts,
);

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pump();
  await tester.pump();
}

void main() {
  setUpAll(loadTestAssets);

  testWidgets('Gauges opens Tyres; every wheel is a touch target with its value and age', (tester) async {
    final h = await Harness.start(tester, tpms: FixedTpmsSource(view()));
    await h.goTo(AppScreen.gauges);
    expect(find.byKey(const ValueKey('gauges-tyres-chip')), findsOneWidget);
    await tapKey(tester, 'gauges-tyres');
    expect(h.services.screens.value, AppScreen.tyres);
    for (final p in TyrePosition.values) {
      final tile = find.byKey(ValueKey('tyre-${p.name}'));
      expect(tile, findsOneWidget, reason: p.name);
      final r = tester.getRect(tile);
      expect(r.height, greaterThanOrEqualTo(kMinTouch), reason: p.name);
      expect(r.width, greaterThanOrEqualTo(kMinTouch), reason: p.name);
      expect(r.bottom, lessThanOrEqualTo(480), reason: p.name);
    }
    expect(h.textOf('tyre-value-truckLf'), '60.0');
    expect(h.textOf('tyre-line-truckLf'), '77 °F · 20 s');
    expect(h.textOf('tyre-value-trailerRr'), '50.0');
    // A tyre that is fine says nothing more: no OK chip anywhere.
    expect(find.text('OK'), findsNothing);
    expect(find.byKey(const ValueKey('tyres-example-limits')), findsOneWidget);
    expect(find.text('UNVERIFIED'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a stale tyre keeps its last value, hatched and marked STALE', (tester) async {
    final tyres = [
      for (final p in TyrePosition.values)
        p == TyrePosition.truckRr
            ? tyre(p, 58, TyreState.stale, age: const Duration(minutes: 16))
            : tyre(p, 60, TyreState.ok),
    ];
    final h = await Harness.start(tester, tpms: FixedTpmsSource(view(tyres: tyres)));
    await h.goTo(AppScreen.tyres);
    final rr = find.byKey(const ValueKey('tyre-truckRr'));
    expect(find.descendant(of: rr, matching: find.text('STALE')), findsOneWidget);
    expect(h.textOf('tyre-line-truckRr'), 'Not heard for 16 min');
    expect(h.textOf('tyre-value-truckRr'), '58.0');
    final value = tester.widget<Text>(find.byKey(const ValueKey('tyre-value-truckRr')));
    final p = Palette.night;
    expect(value.style?.color, p.textDim, reason: 'not drawn as current');
  });

  testWidgets('a lost service shows nothing as current', (tester) async {
    final src = FixedTpmsSource(view());
    final h = await Harness.start(tester, tpms: src);
    await h.goTo(AppScreen.tyres);
    final last = src.view.value;
    src.value = TpmsView(
      link: TpmsLink.lost,
      detail: 'tyre pressure service unavailable: gone',
      trailerHitched: true,
      tyres: last.tyres,
    );
    await tester.pump();
    final lf = find.byKey(const ValueKey('tyre-truckLf'));
    expect(find.descendant(of: lf, matching: find.text('NO DATA')), findsOneWidget);
    expect(h.textOf('tyres-detail'), contains('unavailable'));
    expect(bannerAlerts(h.services).first.title, 'Tyre pressure unavailable');
  });

  testWidgets('tapping a wheel offers the heard sensors and binds one', (tester) async {
    final src = FixedTpmsSource(
      TpmsView(
        link: TpmsLink.connected,
        available: true,
        tyres: [for (final p in TyrePosition.values) Tyre(position: p)],
        heard: const [
          HeardSensor(
            sensorId: '30:5D:BE:00:00:09',
            label: '305DBE',
            reading: TyreReading(pressureKpa: 240, rssiDbm: -70, family: 'ITPMS (K)'),
            fittedAge: Duration(seconds: 8),
          ),
          HeardSensor(
            sensorId: '30:5D:BE:00:00:0A',
            label: '305DBE',
            reading: TyreReading(pressureKpa: 2, rssiDbm: -85, family: 'ITPMS (K)'),
          ),
        ],
        unsupported: const [
          UnsupportedSensor(address: 'B0:E9:FE:12:34:56', family: 'Woan (company 0x0969)', detail: 'no readings'),
        ],
      ),
    );
    final h = await Harness.start(tester, tpms: src);
    await h.goTo(AppScreen.tyres);
    await tapKey(tester, 'tyre-truckLf');
    expect(find.byKey(const ValueKey('tyres-heard-30:5D:BE:00:00:09')), findsOneWidget);
    expect(find.byKey(const ValueKey('tyres-unsupported-B0:E9:FE:12:34:56')), findsOneWidget);
    expect(h.textOf('tyres-bind-title'), 'Truck, left front');
    expect(find.byKey(const ValueKey('tyres-fitted-30:5D:BE:00:00:09')), findsOneWidget);
    expect(find.byKey(const ValueKey('tyres-fitted-30:5D:BE:00:00:0A')), findsNothing);
    expect(find.textContaining('Off a tyre'), findsOneWidget);
    await tapKey(tester, 'tyres-heard-30:5D:BE:00:00:09');
    expect(src.calls, ['bind truckLf 30:5D:BE:00:00:09']);
    expect(find.byKey(const ValueKey('tyre-truckLf')), findsOneWidget, reason: 'back to the wheels');
  });

  testWidgets('the trailer switch hides its tyres', (tester) async {
    final src = SimulatedTpmsSource(autoRun: false);
    final h = await Harness.start(tester, tpms: src);
    await h.goTo(AppScreen.tyres);
    expect(find.byKey(const ValueKey('tyre-trailerFl')), findsOneWidget);
    await tapKey(tester, 'tyres-trailer');
    expect(find.byKey(const ValueKey('tyre-trailerFl')), findsNothing);
    expect(find.byKey(const ValueKey('tyres-no-trailer')), findsOneWidget);
  });

  testWidgets("the service's alerts show in the banner in the driver's units, on every screen", (tester) async {
    final src = FixedTpmsSource(
      view(
        alerts: const [
          TpmsAlert(
            level: TpmsAlertLevel.critical,
            kind: TpmsAlertKind.low,
            position: TyrePosition.trailerRr,
            pressureKpa: 30 * kpaPerPsi,
            targetKpa: 50 * kpaPerPsi,
          ),
        ],
      ),
    );
    final h = await Harness.start(tester, tpms: src, scenario: 'warm_idle');
    for (final screen in [AppScreen.home, AppScreen.media, AppScreen.tyres]) {
      await h.goTo(screen);
      final tyreAlerts = bannerAlerts(h.services).where((a) => a.title.contains('tyre'));
      expect(tyreAlerts.single.title, 'Trailer right rear tyre low', reason: screen.name);
      expect(tyreAlerts.single.detail, '30.0 psi, target 50.0 psi');
      expect(tyreAlerts.single.level, AlertLevel.critical);
      expect(find.byKey(const ValueKey('alert-banner')), findsOneWidget, reason: screen.name);
    }
  });

  test('alerts are worded for each kind', () {
    String title(TpmsAlertKind k) => tpmsAlerts(
      view(
        alerts: [TpmsAlert(level: TpmsAlertLevel.advisory, kind: k, position: TyrePosition.truckLf, age: const Duration(minutes: 20), batteryV: 2.4, rateKpaPerMin: 3 * kpaPerPsi, temperatureC: 90)],
      ),
      UnitSystem.imperial,
    ).single.title;
    expect(title(TpmsAlertKind.fastLeak), 'Left front tyre losing air');
    expect(title(TpmsAlertKind.notHeard), 'Left front tyre sensor not heard');
    expect(title(TpmsAlertKind.lowBattery), 'Left front tyre sensor battery low');
    expect(title(TpmsAlertKind.hot), 'Left front tyre hot');
    final metric = tpmsAlerts(
      view(
        alerts: const [TpmsAlert(level: TpmsAlertLevel.critical, kind: TpmsAlertKind.low, position: TyrePosition.truckLf, pressureKpa: 300, targetKpa: 414)],
      ),
      UnitSystem.metric,
    ).single;
    expect(metric.detail, '300 kPa, target 414 kPa');
  });

  test('no service in the build raises nothing', () {
    expect(tpmsAlerts(UnavailableTpmsSource().view.value, UnitSystem.imperial), isEmpty);
  });
}
