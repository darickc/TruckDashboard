// The dashboard's clock follows the time zone navigation finds from the
// truck's position (ADR-0055).
import 'package:f250_infotainment/core/wall_clock.dart';
import 'package:f250_infotainment/gen/f250/nav/v1/position.pb.dart' as pb;
import 'package:f250_infotainment/nav/grpc_position_source.dart';
import 'package:f250_infotainment/nav/position_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

const boise = LocalZone(name: 'America/Boise', offset: Duration(hours: -7), abbreviation: 'MST');
const chicago = LocalZone(name: 'America/Chicago', offset: Duration(hours: -6), abbreviation: 'CST');

PositionState withZone(LocalZone? z) => PositionState(
      link: PositionLink.connected,
      report: PositionReport(
        status: FixStatus.fix3d,
        receivedAt: Duration.zero,
        current: true,
        staleAfter: const Duration(seconds: 3),
        timeZone: z,
      ),
    );

void main() {
  final instant = DateTime.utc(2026, 12, 1, 3, 54);

  test('wall time in the zone, else the head unit\'s own', () {
    final c = WallClock(now: () => instant);
    expect(c.now(), instant.toLocal(), reason: 'no zone yet');
    c.value = boise;
    final t = c.now();
    expect((t.year, t.month, t.day, t.hour, t.minute), (2026, 11, 30, 20, 54));
    expect(t.weekday, DateTime.monday);
    c.value = chicago;
    expect(c.local(instant).hour, 21);
  });

  test('follows the position, and keeps the last zone when a report has none', () {
    final position = ValueNotifier(const PositionState(link: PositionLink.connecting));
    final c = WallClock.following(position, now: () => instant);
    expect(c.value, isNull);
    position.value = withZone(boise);
    expect(c.value, boise);
    position.value = withZone(chicago);
    expect(c.value, chicago);
    // navigation down, or a report without one: still where the truck was.
    position.value = const PositionState(link: PositionLink.lost);
    expect(c.value, chicago);
    position.value = withZone(null);
    expect(c.value, chicago);
  });

  test('from navigation\'s message', () {
    LocalZone? zone(pb.Position p) => reportFromPb(p, Duration.zero).timeZone;
    final p = pb.Position(status: pb.FixStatus.FIX_STATUS_FIX_3D)
      ..timeZone = pb.TimeZone(
        name: 'America/Boise',
        utcOffsetS: -21600,
        abbreviation: 'MDT',
        source: pb.TimeZoneSource.TIME_ZONE_SOURCE_GPS,
      );
    expect(zone(p), const LocalZone(name: 'America/Boise', offset: Duration(hours: -6), abbreviation: 'MDT'));
    p.timeZone.source = pb.TimeZoneSource.TIME_ZONE_SOURCE_KEPT;
    expect(zone(p)!.fromGps, isFalse);
    expect(zone(pb.Position()), isNull, reason: 'none sent: the head unit\'s zone');
    expect(zone(pb.Position()..timeZone = pb.TimeZone()), isNull, reason: 'empty name');
  });

  test('described for Settings', () {
    expect(describeZone(null), 'Time zone: the head unit\'s (no GPS fix yet)');
    expect(describeZone(boise), 'Time zone: America/Boise (MST) · GPS');
    expect(describeZone(const LocalZone(name: 'America/Phoenix', offset: Duration(hours: -7), fromGps: false)),
        'Time zone: America/Phoenix · last GPS position');
  });
}
