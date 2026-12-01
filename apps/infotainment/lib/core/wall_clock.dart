import 'package:flutter/foundation.dart';

import '../nav/position_state.dart';

/// The local time zone navigation found from the truck's position (ADR-0055).
@immutable
class LocalZone {
  const LocalZone({required this.name, required this.offset, this.abbreviation = '', this.fromGps = true});

  /// IANA name: "America/Boise".
  final String name;

  /// From UTC, now, daylight saving included.
  final Duration offset;

  /// "MST", or empty.
  final String abbreviation;

  /// From a fix since navigation started; false: kept from before.
  final bool fromGps;

  @override
  bool operator ==(Object other) =>
      other is LocalZone &&
      other.name == name &&
      other.offset == offset &&
      other.abbreviation == abbreviation &&
      other.fromGps == fromGps;

  @override
  int get hashCode => Object.hash(name, offset, abbreviation, fromGps);
}

/// The time the dashboard shows: in the zone navigation reports from the
/// truck's position, else in the head unit's own (the image's, ADR-0055).
/// The last zone heard is kept while navigation is down: it says where the
/// truck was, which is where it most likely still is.
///
/// [local] returns a DateTime whose fields (hour, day, weekday) read as the
/// wall time there. With a zone it is a UTC DateTime shifted by the offset,
/// so never call toLocal() on it, and never use it as an instant.
class WallClock extends ValueNotifier<LocalZone?> {
  WallClock({DateTime Function()? now}) : _now = now ?? DateTime.now, super(null);

  /// Follows [position]'s reports.
  factory WallClock.following(ValueListenable<PositionState> position, {DateTime Function()? now}) {
    final c = WallClock(now: now);
    void hear() {
      final z = position.value.report?.timeZone;
      if (z != null) c.value = z;
    }

    position.addListener(hear);
    hear();
    return c;
  }

  final DateTime Function() _now;

  /// [instant] as the wall time to show.
  DateTime local(DateTime instant) {
    final z = value;
    return z == null ? instant.toLocal() : instant.toUtc().add(z.offset);
  }

  /// Now, as the wall time to show.
  DateTime now() => local(_now());
}

/// The clock's zone, for Settings › Display: "Time zone: America/Boise
/// (MST) · GPS", "… · last GPS position", or the head unit's own before any.
String describeZone(LocalZone? z) {
  if (z == null) return 'Time zone: the head unit\'s (no GPS fix yet)';
  final abbr = z.abbreviation.isEmpty ? '' : ' (${z.abbreviation})';
  return 'Time zone: ${z.name}$abbr · ${z.fromGps ? 'GPS' : 'last GPS position'}';
}
