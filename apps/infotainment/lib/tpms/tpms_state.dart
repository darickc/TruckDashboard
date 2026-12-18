import 'dart:async';

import 'package:flutter/foundation.dart';

/// Tyre pressure as services/tpms reports it from the sensors'
/// advertisements (f250.tpms.v1, ADR-0057). The dashboard never talks to
/// the radio: it asks the service. Pressures are gauge kPa, temperatures °C.
enum TyrePosition {
  truckLf,
  truckRf,
  truckLr,
  truckRr,
  truckSpare,
  trailerFl,
  trailerFr,
  trailerRl,
  trailerRr;

  bool get isTrailer => index >= TyrePosition.trailerFl.index;

  String get label => switch (this) {
    TyrePosition.truckLf => 'Left front',
    TyrePosition.truckRf => 'Right front',
    TyrePosition.truckLr => 'Left rear',
    TyrePosition.truckRr => 'Right rear',
    TyrePosition.truckSpare => 'Spare',
    TyrePosition.trailerFl => 'Trailer left front',
    TyrePosition.trailerFr => 'Trailer right front',
    TyrePosition.trailerRl => 'Trailer left rear',
    TyrePosition.trailerRr => 'Trailer right rear',
  };

  /// Short, for the wheel tiles.
  String get short => switch (this) {
    TyrePosition.truckLf || TyrePosition.trailerFl => 'LF',
    TyrePosition.truckRf || TyrePosition.trailerFr => 'RF',
    TyrePosition.truckLr || TyrePosition.trailerRl => 'LR',
    TyrePosition.truckRr || TyrePosition.trailerRr => 'RR',
    TyrePosition.truckSpare => 'Spare',
  };
}

enum TyreState { unknown, noSensor, waiting, ok, low, high, hot, fastLeak, stale }

enum TpmsLink { connecting, connected, lost }

enum TpmsAlertLevel { advisory, critical }

enum TpmsAlertKind { unknown, low, high, hot, fastLeak, notHeard, lowBattery }

@immutable
class TyreReading {
  const TyreReading({
    required this.pressureKpa,
    this.temperatureC,
    this.batteryV,
    this.age = Duration.zero,
    this.rssiDbm = 0,
    this.family = '',
    this.verified = false,
  });

  final double pressureKpa;
  final double? temperatureC;
  final double? batteryV;

  /// How old the reading was when the service sent it.
  final Duration age;

  /// 0: unknown.
  final int rssiDbm;
  final String family;

  /// A gauge has checked this position (VERIFIED_ON_TRUCK); otherwise the
  /// formula is IMPORTED_UNVERIFIED.
  final bool verified;

  @override
  bool operator ==(Object other) =>
      other is TyreReading &&
      other.pressureKpa == pressureKpa &&
      other.temperatureC == temperatureC &&
      other.batteryV == batteryV &&
      other.age == age &&
      other.rssiDbm == rssiDbm &&
      other.family == family &&
      other.verified == verified;

  @override
  int get hashCode => Object.hash(pressureKpa, temperatureC, batteryV, age, rssiDbm, family, verified);
}

@immutable
class Tyre {
  const Tyre({
    required this.position,
    this.sensorId = '',
    this.reading,
    this.state = TyreState.noSensor,
    this.targetKpa = 0,
    this.lowKpa = 0,
    this.highKpa = 0,
  });

  final TyrePosition position;

  /// Empty: no sensor on this wheel.
  final String sensorId;
  final TyreReading? reading;
  final TyreState state;
  final double targetKpa;
  final double lowKpa;
  final double highKpa;

  /// A reading that may be shown as current: heard within the stale time.
  bool get isCurrent => reading != null && state != TyreState.stale && state != TyreState.waiting;
}

/// A sensor heard that no wheel has, offered for binding.
@immutable
class HeardSensor {
  const HeardSensor({required this.sensorId, this.label = '', required this.reading});
  final String sensorId;

  /// What's printed on the sensor, if the family says ("305DBE").
  final String label;
  final TyreReading reading;
}

/// A device that looks like a tyre sensor whose readings can't be decoded.
@immutable
class UnsupportedSensor {
  const UnsupportedSensor({required this.address, this.family = '', this.detail = '', this.age = Duration.zero});
  final String address;
  final String family;
  final String detail;
  final Duration age;
}

@immutable
class TpmsAlert {
  const TpmsAlert({
    required this.level,
    required this.kind,
    required this.position,
    this.pressureKpa = 0,
    this.targetKpa = 0,
    this.temperatureC = 0,
    this.age = Duration.zero,
    this.rateKpaPerMin = 0,
    this.batteryV = 0,
  });

  final TpmsAlertLevel level;
  final TpmsAlertKind kind;
  final TyrePosition position;
  final double pressureKpa;
  final double targetKpa;
  final double temperatureC;
  final Duration age;
  final double rateKpaPerMin;
  final double batteryV;
}

/// What the Tyres screen and the banner see.
@immutable
class TpmsView {
  const TpmsView({
    required this.link,
    this.available = false,
    this.detail = '',
    this.simulated = false,
    this.adapter = '',
    this.trailerHitched = false,
    this.tyres = const [],
    this.heard = const [],
    this.unsupported = const [],
    this.alerts = const [],
    this.exampleLimits = false,
  });

  final TpmsLink link;

  /// The service is listening to the radio. [detail] says why not.
  final bool available;
  final String detail;
  final bool simulated;
  final String adapter;
  final bool trailerHitched;

  /// Every position, the trailer's too.
  final List<Tyre> tyres;
  final List<HeardSensor> heard;
  final List<UnsupportedSensor> unsupported;

  /// Critical first. The service leaves out an unhitched trailer's.
  final List<TpmsAlert> alerts;

  /// The limits are the service's built-in examples, not the placard.
  final bool exampleLimits;

  /// Readings may be shown as current only while the service is reached.
  bool get live => link == TpmsLink.connected;

  Tyre? tyre(TyrePosition p) {
    for (final t in tyres) {
      if (t.position == p) return t;
    }
    return null;
  }

  /// Positions shown: the truck's, and the trailer's when it's hitched.
  bool shown(TyrePosition p) => !p.isTrailer || trailerHitched;
}

/// services/tpms, or a stand-in. Calls return an error to show, or null.
abstract class TpmsSource {
  ValueListenable<TpmsView> get view;
  void start();
  void stop();

  /// Puts [sensorId] on [position]; empty takes the wheel's sensor off.
  Future<String?> bind(TyrePosition position, String sensorId);
  Future<String?> setTrailerHitched(bool hitched);
}

/// No TPMS service: the Tyres screen says so.
class UnavailableTpmsSource implements TpmsSource {
  UnavailableTpmsSource([String why = 'no tyre pressure service in this build'])
    : _view = ValueNotifier(TpmsView(link: TpmsLink.lost, detail: why));

  final ValueNotifier<TpmsView> _view;

  @override
  ValueListenable<TpmsView> get view => _view;
  @override
  void start() {}
  @override
  void stop() {}
  @override
  Future<String?> bind(TyrePosition position, String sensorId) async => _view.value.detail;
  @override
  Future<String?> setTrailerHitched(bool hitched) async => _view.value.detail;
}

const _kpaPerPsi = 6.894757;

/// Made-up sensors for the browser preview and tests, labelled simulated:
/// eight on their wheels, one on none, the trailer hitched, every reading
/// steady and a few seconds old. services/tpms's `--simulate` has the
/// leak scenarios; this one only binds and switches the trailer.
class SimulatedTpmsSource implements TpmsSource {
  SimulatedTpmsSource({this.autoRun = true});

  /// Ages count up every second (off in tests).
  final bool autoRun;

  static const _psi = {
    TyrePosition.truckLf: 60.0,
    TyrePosition.truckRf: 61.0,
    TyrePosition.truckLr: 59.5,
    TyrePosition.truckRr: 60.5,
    TyrePosition.trailerFl: 50.0,
    TyrePosition.trailerFr: 49.5,
    TyrePosition.trailerRl: 50.5,
    TyrePosition.trailerRr: 50.0,
  };

  static String _id(int n) => '30:5D:BE:00:00:0$n';

  final Map<TyrePosition, String> _wheels = {
    for (final (i, p) in _psi.keys.indexed) p: _id(i + 1),
  };
  final Map<String, double> _sensors = {
    for (final (i, psi) in _psi.values.indexed) _id(i + 1): psi,
    _id(9): 35.0,
  };
  bool _trailer = true;
  int _tick = 0;
  Timer? _timer;

  late final ValueNotifier<TpmsView> _view = ValueNotifier(_make());

  @override
  ValueListenable<TpmsView> get view => _view;

  TyreReading _reading(String id) => TyreReading(
    pressureKpa: _sensors[id]! * _kpaPerPsi,
    temperatureC: 24,
    batteryV: 3.0,
    age: Duration(seconds: _tick % 4),
    rssiDbm: -60,
    family: 'ITPMS (K)',
  );

  TpmsView _make() {
    final target = {for (final p in TyrePosition.values) p: (p.isTrailer ? 50.0 : 60.0) * _kpaPerPsi};
    return TpmsView(
      link: TpmsLink.connected,
      available: true,
      simulated: true,
      trailerHitched: _trailer,
      exampleLimits: true,
      tyres: List.unmodifiable([
        for (final p in TyrePosition.values)
          () {
            final id = _wheels[p];
            final t = target[p]!;
            return Tyre(
              position: p,
              sensorId: id ?? '',
              reading: id == null ? null : _reading(id),
              state: id == null ? TyreState.noSensor : TyreState.ok,
              targetKpa: t,
              lowKpa: t * 0.75,
              highKpa: t * 1.2,
            );
          }(),
      ]),
      heard: List.unmodifiable([
        for (final id in _sensors.keys)
          if (!_wheels.containsValue(id)) HeardSensor(sensorId: id, label: '305DBE', reading: _reading(id)),
      ]),
    );
  }

  @override
  void start() {
    if (!autoRun || _timer != null) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _tick++;
      _view.value = _make();
    });
  }

  @override
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  Future<String?> bind(TyrePosition position, String sensorId) async {
    _wheels.removeWhere((_, id) => id == sensorId);
    if (sensorId.isEmpty) {
      _wheels.remove(position);
    } else {
      _wheels[position] = sensorId;
    }
    _view.value = _make();
    return null;
  }

  @override
  Future<String?> setTrailerHitched(bool hitched) async {
    _trailer = hitched;
    _view.value = _make();
    return null;
  }
}
