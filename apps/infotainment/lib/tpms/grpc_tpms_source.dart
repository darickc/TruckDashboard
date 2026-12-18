import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:grpc/grpc.dart';

import '../data/gateway_connection.dart';
import '../gen/f250/tpms/v1/tpms.pbgrpc.dart' as pb;
import 'tpms_state.dart';

TpmsSource createGrpcTpmsSource(GatewayEndpoint endpoint) => GrpcTpmsSource(endpoint: endpoint);

/// services/tpms's `TpmsService` over gRPC (ADR-0057). Watches the status
/// and reconnects after a lost link; calls that fail are answers, never
/// exceptions. A lost link keeps the last view with [TpmsLink.lost], so
/// nothing in it is shown as current.
class GrpcTpmsSource implements TpmsSource {
  GrpcTpmsSource({required this.endpoint, this.retry = const Duration(seconds: 2)});

  final GatewayEndpoint endpoint;
  final Duration retry;

  final ValueNotifier<TpmsView> _view = ValueNotifier(const TpmsView(link: TpmsLink.connecting));
  ClientChannel? _channel;
  pb.TpmsServiceClient? _client;
  StreamSubscription<pb.WatchTpmsResponse>? _sub;
  Timer? _retryTimer;
  bool _running = false;

  @override
  ValueListenable<TpmsView> get view => _view;

  @override
  void start() {
    if (_running) return;
    _running = true;
    final (host, port) = switch (endpoint) {
      UnixEndpoint(:final path) => (InternetAddress(path, type: InternetAddressType.unix), 0),
      TcpEndpoint(:final host, :final port) => (host as Object, port),
    };
    _channel = ClientChannel(
      host,
      port: port,
      options: const ChannelOptions(credentials: ChannelCredentials.insecure()),
    );
    _client = pb.TpmsServiceClient(_channel!);
    _watch();
  }

  void _watch() {
    final client = _client;
    if (!_running || client == null) return;
    _sub?.cancel();
    _sub = client.watchTpms(pb.WatchTpmsRequest()).listen(
      (r) => _view.value = tpmsViewFromPb(r.status),
      onError: (Object e) => _lost(e is GrpcError ? (e.message ?? e.codeName) : '$e'),
      onDone: () => _lost('the tyre pressure service closed the stream'),
    );
  }

  void _lost(String why) {
    final last = _view.value;
    _view.value = TpmsView(
      link: TpmsLink.lost,
      detail: 'tyre pressure service unavailable: $why',
      simulated: last.simulated,
      trailerHitched: last.trailerHitched,
      tyres: last.tyres,
      exampleLimits: last.exampleLimits,
    );
    _retryTimer?.cancel();
    if (_running) _retryTimer = Timer(retry, _watch);
  }

  @override
  void stop() {
    _running = false;
    _retryTimer?.cancel();
    _sub?.cancel();
    _channel?.shutdown();
    _channel = null;
    _client = null;
  }

  Future<String?> _call(Future<void> Function(pb.TpmsServiceClient c) f) async {
    final c = _client;
    if (c == null) return 'not connected to the tyre pressure service';
    try {
      await f(c);
      return null;
    } catch (e) {
      return e is GrpcError ? (e.message ?? e.codeName) : '$e';
    }
  }

  @override
  Future<String?> bind(TyrePosition position, String sensorId) => _call(
    (c) => c.bindSensor(pb.BindSensorRequest(position: positionToPb(position), sensorId: sensorId)),
  );

  @override
  Future<String?> setTrailerHitched(bool hitched) =>
      _call((c) => c.setTrailerHitched(pb.SetTrailerHitchedRequest(hitched: hitched)));
}

pb.Position positionToPb(TyrePosition p) => switch (p) {
  TyrePosition.truckLf => pb.Position.POSITION_TRUCK_LF,
  TyrePosition.truckRf => pb.Position.POSITION_TRUCK_RF,
  TyrePosition.truckLr => pb.Position.POSITION_TRUCK_LR,
  TyrePosition.truckRr => pb.Position.POSITION_TRUCK_RR,
  TyrePosition.trailerFl => pb.Position.POSITION_TRAILER_FL,
  TyrePosition.trailerFr => pb.Position.POSITION_TRAILER_FR,
  TyrePosition.trailerRl => pb.Position.POSITION_TRAILER_RL,
  TyrePosition.trailerRr => pb.Position.POSITION_TRAILER_RR,
};

TyrePosition? positionFromPb(pb.Position p) {
  for (final q in TyrePosition.values) {
    if (positionToPb(q) == p) return q;
  }
  return null;
}

TyreReading _reading(pb.Reading r) => TyreReading(
  pressureKpa: r.pressureKpa,
  temperatureC: r.hasTemperatureC() ? r.temperatureC : null,
  batteryV: r.hasBatteryV() ? r.batteryV : null,
  age: Duration(milliseconds: r.ageMs.toInt()),
  rssiDbm: r.rssiDbm,
  family: r.family,
  verified: r.provenance == pb.Provenance.PROVENANCE_VERIFIED_ON_TRUCK,
);

/// The service's status as the dashboard's model. Values a newer service
/// adds read as unknown, and are dropped where they'd need a position.
TpmsView tpmsViewFromPb(pb.TpmsStatus s) => TpmsView(
  link: TpmsLink.connected,
  available: s.available,
  detail: s.detail,
  simulated: s.simulated,
  adapter: s.adapter,
  trailerHitched: s.trailerHitched,
  exampleLimits: s.exampleLimits,
  tyres: List.unmodifiable([
    for (final t in s.tyres)
      if (positionFromPb(t.position) case final p?)
        Tyre(
          position: p,
          sensorId: t.sensorId,
          reading: t.hasReading() ? _reading(t.reading) : null,
          state: switch (t.state) {
            pb.TyreState.TYRE_STATE_NO_SENSOR => TyreState.noSensor,
            pb.TyreState.TYRE_STATE_WAITING => TyreState.waiting,
            pb.TyreState.TYRE_STATE_OK => TyreState.ok,
            pb.TyreState.TYRE_STATE_LOW => TyreState.low,
            pb.TyreState.TYRE_STATE_HIGH => TyreState.high,
            pb.TyreState.TYRE_STATE_HOT => TyreState.hot,
            pb.TyreState.TYRE_STATE_FAST_LEAK => TyreState.fastLeak,
            pb.TyreState.TYRE_STATE_STALE => TyreState.stale,
            _ => TyreState.unknown,
          },
          targetKpa: t.targetKpa,
          lowKpa: t.lowKpa,
          highKpa: t.highKpa,
        ),
  ]),
  heard: List.unmodifiable([
    for (final h in s.heard)
      HeardSensor(
        sensorId: h.sensorId,
        label: h.label,
        reading: _reading(h.reading),
        fittedAge: h.hasFittedAgeMs() ? Duration(milliseconds: h.fittedAgeMs.toInt()) : null,
      ),
  ]),
  unsupported: List.unmodifiable([
    for (final u in s.unsupported)
      UnsupportedSensor(
        address: u.address,
        family: u.family,
        detail: u.detail,
        age: Duration(milliseconds: u.ageMs.toInt()),
      ),
  ]),
  alerts: List.unmodifiable([
    for (final a in s.alerts)
      if (positionFromPb(a.position) case final p?)
        TpmsAlert(
          level: a.level == pb.AlertLevel.ALERT_LEVEL_CRITICAL ? TpmsAlertLevel.critical : TpmsAlertLevel.advisory,
          kind: switch (a.kind) {
            pb.AlertKind.ALERT_KIND_LOW => TpmsAlertKind.low,
            pb.AlertKind.ALERT_KIND_HIGH => TpmsAlertKind.high,
            pb.AlertKind.ALERT_KIND_HOT => TpmsAlertKind.hot,
            pb.AlertKind.ALERT_KIND_FAST_LEAK => TpmsAlertKind.fastLeak,
            pb.AlertKind.ALERT_KIND_NOT_HEARD => TpmsAlertKind.notHeard,
            pb.AlertKind.ALERT_KIND_LOW_BATTERY => TpmsAlertKind.lowBattery,
            _ => TpmsAlertKind.unknown,
          },
          position: p,
          pressureKpa: a.pressureKpa,
          targetKpa: a.targetKpa,
          temperatureC: a.temperatureC,
          age: Duration(milliseconds: a.ageMs.toInt()),
          rateKpaPerMin: a.rateKpaPerMin,
          batteryV: a.batteryV,
        ),
  ]),
);
