// This is a generated file - do not edit.
//
// Generated from f250/tpms/v1/tpms.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports

import 'dart:core' as $core;

import 'package:protobuf/protobuf.dart' as $pb;

class Position extends $pb.ProtobufEnum {
  static const Position POSITION_UNSPECIFIED =
      Position._(0, _omitEnumNames ? '' : 'POSITION_UNSPECIFIED');
  static const Position POSITION_TRUCK_LF =
      Position._(1, _omitEnumNames ? '' : 'POSITION_TRUCK_LF');
  static const Position POSITION_TRUCK_RF =
      Position._(2, _omitEnumNames ? '' : 'POSITION_TRUCK_RF');
  static const Position POSITION_TRUCK_LR =
      Position._(3, _omitEnumNames ? '' : 'POSITION_TRUCK_LR');
  static const Position POSITION_TRUCK_RR =
      Position._(4, _omitEnumNames ? '' : 'POSITION_TRUCK_RR');
  static const Position POSITION_TRUCK_SPARE =
      Position._(5, _omitEnumNames ? '' : 'POSITION_TRUCK_SPARE');

  /// The trailer's front axle, left and right.
  static const Position POSITION_TRAILER_FL =
      Position._(6, _omitEnumNames ? '' : 'POSITION_TRAILER_FL');
  static const Position POSITION_TRAILER_FR =
      Position._(7, _omitEnumNames ? '' : 'POSITION_TRAILER_FR');

  /// The trailer's rear axle.
  static const Position POSITION_TRAILER_RL =
      Position._(8, _omitEnumNames ? '' : 'POSITION_TRAILER_RL');
  static const Position POSITION_TRAILER_RR =
      Position._(9, _omitEnumNames ? '' : 'POSITION_TRAILER_RR');

  static const $core.List<Position> values = <Position>[
    POSITION_UNSPECIFIED,
    POSITION_TRUCK_LF,
    POSITION_TRUCK_RF,
    POSITION_TRUCK_LR,
    POSITION_TRUCK_RR,
    POSITION_TRUCK_SPARE,
    POSITION_TRAILER_FL,
    POSITION_TRAILER_FR,
    POSITION_TRAILER_RL,
    POSITION_TRAILER_RR,
  ];

  static final $core.List<Position?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 9);
  static Position? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const Position._(super.value, super.name);
}

/// Where a family's formula stands (CLAUDE.md rule 2).
class Provenance extends $pb.ProtobufEnum {
  static const Provenance PROVENANCE_UNSPECIFIED =
      Provenance._(0, _omitEnumNames ? '' : 'PROVENANCE_UNSPECIFIED');

  /// From a reverse-engineered decoder; not checked against a gauge.
  static const Provenance PROVENANCE_IMPORTED_UNVERIFIED =
      Provenance._(1, _omitEnumNames ? '' : 'PROVENANCE_IMPORTED_UNVERIFIED');

  /// This position has a VERIFICATION_LOG entry against a gauge.
  static const Provenance PROVENANCE_VERIFIED_ON_TRUCK =
      Provenance._(2, _omitEnumNames ? '' : 'PROVENANCE_VERIFIED_ON_TRUCK');

  static const $core.List<Provenance> values = <Provenance>[
    PROVENANCE_UNSPECIFIED,
    PROVENANCE_IMPORTED_UNVERIFIED,
    PROVENANCE_VERIFIED_ON_TRUCK,
  ];

  static final $core.List<Provenance?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 2);
  static Provenance? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const Provenance._(super.value, super.name);
}

class TyreState extends $pb.ProtobufEnum {
  static const TyreState TYRE_STATE_UNSPECIFIED =
      TyreState._(0, _omitEnumNames ? '' : 'TYRE_STATE_UNSPECIFIED');

  /// No sensor bound to this wheel.
  static const TyreState TYRE_STATE_NO_SENSOR =
      TyreState._(1, _omitEnumNames ? '' : 'TYRE_STATE_NO_SENSOR');

  /// Bound, not heard since the service started.
  static const TyreState TYRE_STATE_WAITING =
      TyreState._(2, _omitEnumNames ? '' : 'TYRE_STATE_WAITING');
  static const TyreState TYRE_STATE_OK =
      TyreState._(3, _omitEnumNames ? '' : 'TYRE_STATE_OK');
  static const TyreState TYRE_STATE_LOW =
      TyreState._(4, _omitEnumNames ? '' : 'TYRE_STATE_LOW');
  static const TyreState TYRE_STATE_HIGH =
      TyreState._(5, _omitEnumNames ? '' : 'TYRE_STATE_HIGH');
  static const TyreState TYRE_STATE_HOT =
      TyreState._(6, _omitEnumNames ? '' : 'TYRE_STATE_HOT');
  static const TyreState TYRE_STATE_FAST_LEAK =
      TyreState._(7, _omitEnumNames ? '' : 'TYRE_STATE_FAST_LEAK');

  /// Not heard for the stale time: the reading is the last good one.
  static const TyreState TYRE_STATE_STALE =
      TyreState._(8, _omitEnumNames ? '' : 'TYRE_STATE_STALE');

  static const $core.List<TyreState> values = <TyreState>[
    TYRE_STATE_UNSPECIFIED,
    TYRE_STATE_NO_SENSOR,
    TYRE_STATE_WAITING,
    TYRE_STATE_OK,
    TYRE_STATE_LOW,
    TYRE_STATE_HIGH,
    TYRE_STATE_HOT,
    TYRE_STATE_FAST_LEAK,
    TYRE_STATE_STALE,
  ];

  static final $core.List<TyreState?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 8);
  static TyreState? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const TyreState._(super.value, super.name);
}

class AlertLevel extends $pb.ProtobufEnum {
  static const AlertLevel ALERT_LEVEL_UNSPECIFIED =
      AlertLevel._(0, _omitEnumNames ? '' : 'ALERT_LEVEL_UNSPECIFIED');
  static const AlertLevel ALERT_LEVEL_ADVISORY =
      AlertLevel._(1, _omitEnumNames ? '' : 'ALERT_LEVEL_ADVISORY');
  static const AlertLevel ALERT_LEVEL_CRITICAL =
      AlertLevel._(2, _omitEnumNames ? '' : 'ALERT_LEVEL_CRITICAL');

  static const $core.List<AlertLevel> values = <AlertLevel>[
    ALERT_LEVEL_UNSPECIFIED,
    ALERT_LEVEL_ADVISORY,
    ALERT_LEVEL_CRITICAL,
  ];

  static final $core.List<AlertLevel?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 2);
  static AlertLevel? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const AlertLevel._(super.value, super.name);
}

class AlertKind extends $pb.ProtobufEnum {
  static const AlertKind ALERT_KIND_UNSPECIFIED =
      AlertKind._(0, _omitEnumNames ? '' : 'ALERT_KIND_UNSPECIFIED');
  static const AlertKind ALERT_KIND_LOW =
      AlertKind._(1, _omitEnumNames ? '' : 'ALERT_KIND_LOW');
  static const AlertKind ALERT_KIND_HIGH =
      AlertKind._(2, _omitEnumNames ? '' : 'ALERT_KIND_HIGH');
  static const AlertKind ALERT_KIND_HOT =
      AlertKind._(3, _omitEnumNames ? '' : 'ALERT_KIND_HOT');
  static const AlertKind ALERT_KIND_FAST_LEAK =
      AlertKind._(4, _omitEnumNames ? '' : 'ALERT_KIND_FAST_LEAK');

  /// A bound sensor not heard for the stale time.
  static const AlertKind ALERT_KIND_NOT_HEARD =
      AlertKind._(5, _omitEnumNames ? '' : 'ALERT_KIND_NOT_HEARD');
  static const AlertKind ALERT_KIND_LOW_BATTERY =
      AlertKind._(6, _omitEnumNames ? '' : 'ALERT_KIND_LOW_BATTERY');

  static const $core.List<AlertKind> values = <AlertKind>[
    ALERT_KIND_UNSPECIFIED,
    ALERT_KIND_LOW,
    ALERT_KIND_HIGH,
    ALERT_KIND_HOT,
    ALERT_KIND_FAST_LEAK,
    ALERT_KIND_NOT_HEARD,
    ALERT_KIND_LOW_BATTERY,
  ];

  static final $core.List<AlertKind?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 6);
  static AlertKind? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const AlertKind._(super.value, super.name);
}

const $core.bool _omitEnumNames =
    $core.bool.fromEnvironment('protobuf.omit_enum_names');
