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

import 'package:fixnum/fixnum.dart' as $fixnum;
import 'package:protobuf/protobuf.dart' as $pb;

import 'tpms.pbenum.dart';

export 'package:protobuf/protobuf.dart' show GeneratedMessageGenericExtensions;

export 'tpms.pbenum.dart';

class Reading extends $pb.GeneratedMessage {
  factory Reading({
    $core.double? pressureKpa,
    $core.double? temperatureC,
    $core.double? batteryV,
    $fixnum.Int64? ageMs,
    $core.int? rssiDbm,
    $core.String? family,
    Provenance? provenance,
  }) {
    final result = Reading._();
    if (pressureKpa != null) result.pressureKpa = pressureKpa;
    if (temperatureC != null) result.temperatureC = temperatureC;
    if (batteryV != null) result.batteryV = batteryV;
    if (ageMs != null) result.ageMs = ageMs;
    if (rssiDbm != null) result.rssiDbm = rssiDbm;
    if (family != null) result.family = family;
    if (provenance != null) result.provenance = provenance;
    return result;
  }

  Reading._();

  factory Reading.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Reading()..mergeFromBuffer(data, registry);
  factory Reading.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Reading()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Reading',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'f250.tpms.v1'),
      createEmptyInstance: Reading.$_createMessage)
    ..aD(1, _omitFieldNames ? '' : 'pressureKpa')
    ..aD(2, _omitFieldNames ? '' : 'temperatureC')
    ..aD(3, _omitFieldNames ? '' : 'batteryV')
    ..a<$fixnum.Int64>(4, _omitFieldNames ? '' : 'ageMs', $pb.PbFieldType.OU6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..aI(5, _omitFieldNames ? '' : 'rssiDbm', fieldType: $pb.PbFieldType.OS3)
    ..aOS(6, _omitFieldNames ? '' : 'family')
    ..aE<Provenance>(7, _omitFieldNames ? '' : 'provenance',
        enumValues: Provenance.values)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Reading clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Reading copyWith(void Function(Reading) updates) =>
      super.copyWith((message) => updates(message as Reading)) as Reading;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Reading() / Reading.new instead')
  static Reading create() => Reading._();
  static $pb.GeneratedMessage $_createMessage() => Reading._();
  @$core.override
  Reading createEmptyInstance() => Reading._();
  @$core.pragma('dart2js:noInline')
  static Reading getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Reading>(Reading.$_createMessage);
  static Reading? _defaultInstance;

  /// Gauge pressure.
  @$pb.TagNumber(1)
  $core.double get pressureKpa => $_getN(0);
  @$pb.TagNumber(1)
  set pressureKpa($core.double value) => $_setDouble(0, value);
  @$pb.TagNumber(1)
  $core.bool hasPressureKpa() => $_has(0);
  @$pb.TagNumber(1)
  void clearPressureKpa() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.double get temperatureC => $_getN(1);
  @$pb.TagNumber(2)
  set temperatureC($core.double value) => $_setDouble(1, value);
  @$pb.TagNumber(2)
  $core.bool hasTemperatureC() => $_has(1);
  @$pb.TagNumber(2)
  void clearTemperatureC() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.double get batteryV => $_getN(2);
  @$pb.TagNumber(3)
  set batteryV($core.double value) => $_setDouble(2, value);
  @$pb.TagNumber(3)
  $core.bool hasBatteryV() => $_has(2);
  @$pb.TagNumber(3)
  void clearBatteryV() => $_clearField(3);

  /// How long ago the sensor sent it, when the status was made.
  @$pb.TagNumber(4)
  $fixnum.Int64 get ageMs => $_getI64(3);
  @$pb.TagNumber(4)
  set ageMs($fixnum.Int64 value) => $_setInt64(3, value);
  @$pb.TagNumber(4)
  $core.bool hasAgeMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearAgeMs() => $_clearField(4);

  /// Signal strength of the last frame heard, dBm (0: unknown).
  @$pb.TagNumber(5)
  $core.int get rssiDbm => $_getIZ(4);
  @$pb.TagNumber(5)
  set rssiDbm($core.int value) => $_setSignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasRssiDbm() => $_has(4);
  @$pb.TagNumber(5)
  void clearRssiDbm() => $_clearField(5);

  /// The decoder's family ("ITPMS (K)", "DJTPMS", "BR").
  @$pb.TagNumber(6)
  $core.String get family => $_getSZ(5);
  @$pb.TagNumber(6)
  set family($core.String value) => $_setString(5, value);
  @$pb.TagNumber(6)
  $core.bool hasFamily() => $_has(5);
  @$pb.TagNumber(6)
  void clearFamily() => $_clearField(6);

  @$pb.TagNumber(7)
  Provenance get provenance => $_getN(6);
  @$pb.TagNumber(7)
  set provenance(Provenance value) => $_setField(7, value);
  @$pb.TagNumber(7)
  $core.bool hasProvenance() => $_has(6);
  @$pb.TagNumber(7)
  void clearProvenance() => $_clearField(7);
}

class Tyre extends $pb.GeneratedMessage {
  factory Tyre({
    Position? position,
    $core.String? sensorId,
    Reading? reading,
    TyreState? state,
    $core.double? targetKpa,
    $core.double? lowKpa,
    $core.double? highKpa,
  }) {
    final result = Tyre._();
    if (position != null) result.position = position;
    if (sensorId != null) result.sensorId = sensorId;
    if (reading != null) result.reading = reading;
    if (state != null) result.state = state;
    if (targetKpa != null) result.targetKpa = targetKpa;
    if (lowKpa != null) result.lowKpa = lowKpa;
    if (highKpa != null) result.highKpa = highKpa;
    return result;
  }

  Tyre._();

  factory Tyre.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Tyre()..mergeFromBuffer(data, registry);
  factory Tyre.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Tyre()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Tyre',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'f250.tpms.v1'),
      createEmptyInstance: Tyre.$_createMessage)
    ..aE<Position>(1, _omitFieldNames ? '' : 'position',
        enumValues: Position.values)
    ..aOS(2, _omitFieldNames ? '' : 'sensorId')
    ..aOM<Reading>(3, _omitFieldNames ? '' : 'reading',
        subBuilder: Reading.$_createMessage)
    ..aE<TyreState>(4, _omitFieldNames ? '' : 'state',
        enumValues: TyreState.values)
    ..aD(5, _omitFieldNames ? '' : 'targetKpa')
    ..aD(6, _omitFieldNames ? '' : 'lowKpa')
    ..aD(7, _omitFieldNames ? '' : 'highKpa')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Tyre clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Tyre copyWith(void Function(Tyre) updates) =>
      super.copyWith((message) => updates(message as Tyre)) as Tyre;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Tyre() / Tyre.new instead')
  static Tyre create() => Tyre._();
  static $pb.GeneratedMessage $_createMessage() => Tyre._();
  @$core.override
  Tyre createEmptyInstance() => Tyre._();
  @$core.pragma('dart2js:noInline')
  static Tyre getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Tyre>(Tyre.$_createMessage);
  static Tyre? _defaultInstance;

  @$pb.TagNumber(1)
  Position get position => $_getN(0);
  @$pb.TagNumber(1)
  set position(Position value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasPosition() => $_has(0);
  @$pb.TagNumber(1)
  void clearPosition() => $_clearField(1);

  /// Empty: no sensor bound.
  @$pb.TagNumber(2)
  $core.String get sensorId => $_getSZ(1);
  @$pb.TagNumber(2)
  set sensorId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSensorId() => $_has(1);
  @$pb.TagNumber(2)
  void clearSensorId() => $_clearField(2);

  /// Absent until the sensor is heard.
  @$pb.TagNumber(3)
  Reading get reading => $_getN(2);
  @$pb.TagNumber(3)
  set reading(Reading value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasReading() => $_has(2);
  @$pb.TagNumber(3)
  void clearReading() => $_clearField(3);
  @$pb.TagNumber(3)
  Reading ensureReading() => $_ensure(2);

  @$pb.TagNumber(4)
  TyreState get state => $_getN(3);
  @$pb.TagNumber(4)
  set state(TyreState value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasState() => $_has(3);
  @$pb.TagNumber(4)
  void clearState() => $_clearField(4);

  /// The limits for this wheel (from the limits file, or the examples).
  @$pb.TagNumber(5)
  $core.double get targetKpa => $_getN(4);
  @$pb.TagNumber(5)
  set targetKpa($core.double value) => $_setDouble(4, value);
  @$pb.TagNumber(5)
  $core.bool hasTargetKpa() => $_has(4);
  @$pb.TagNumber(5)
  void clearTargetKpa() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.double get lowKpa => $_getN(5);
  @$pb.TagNumber(6)
  set lowKpa($core.double value) => $_setDouble(5, value);
  @$pb.TagNumber(6)
  $core.bool hasLowKpa() => $_has(5);
  @$pb.TagNumber(6)
  void clearLowKpa() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.double get highKpa => $_getN(6);
  @$pb.TagNumber(7)
  set highKpa($core.double value) => $_setDouble(6, value);
  @$pb.TagNumber(7)
  $core.bool hasHighKpa() => $_has(6);
  @$pb.TagNumber(7)
  void clearHighKpa() => $_clearField(7);
}

/// A sensor heard but not on any wheel, for binding.
class HeardSensor extends $pb.GeneratedMessage {
  factory HeardSensor({
    $core.String? sensorId,
    $core.String? label,
    Reading? reading,
    $fixnum.Int64? fittedAgeMs,
  }) {
    final result = HeardSensor._();
    if (sensorId != null) result.sensorId = sensorId;
    if (label != null) result.label = label;
    if (reading != null) result.reading = reading;
    if (fittedAgeMs != null) result.fittedAgeMs = fittedAgeMs;
    return result;
  }

  HeardSensor._();

  factory HeardSensor.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      HeardSensor()..mergeFromBuffer(data, registry);
  factory HeardSensor.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      HeardSensor()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'HeardSensor',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'f250.tpms.v1'),
      createEmptyInstance: HeardSensor.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'sensorId')
    ..aOS(2, _omitFieldNames ? '' : 'label')
    ..aOM<Reading>(3, _omitFieldNames ? '' : 'reading',
        subBuilder: Reading.$_createMessage)
    ..a<$fixnum.Int64>(
        4, _omitFieldNames ? '' : 'fittedAgeMs', $pb.PbFieldType.OU6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  HeardSensor clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  HeardSensor copyWith(void Function(HeardSensor) updates) =>
      super.copyWith((message) => updates(message as HeardSensor))
          as HeardSensor;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use HeardSensor() / HeardSensor.new instead')
  static HeardSensor create() => HeardSensor._();
  static $pb.GeneratedMessage $_createMessage() => HeardSensor._();
  @$core.override
  HeardSensor createEmptyInstance() => HeardSensor._();
  @$core.pragma('dart2js:noInline')
  static HeardSensor getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<HeardSensor>(
          HeardSensor.$_createMessage);
  static HeardSensor? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get sensorId => $_getSZ(0);
  @$pb.TagNumber(1)
  set sensorId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSensorId() => $_has(0);
  @$pb.TagNumber(1)
  void clearSensorId() => $_clearField(1);

  /// What's printed on the sensor, if the family says (ITPMS: the first
  /// three bytes of its address, "305DBE").
  @$pb.TagNumber(2)
  $core.String get label => $_getSZ(1);
  @$pb.TagNumber(2)
  set label($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasLabel() => $_has(1);
  @$pb.TagNumber(2)
  void clearLabel() => $_clearField(2);

  @$pb.TagNumber(3)
  Reading get reading => $_getN(2);
  @$pb.TagNumber(3)
  set reading(Reading value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasReading() => $_has(2);
  @$pb.TagNumber(3)
  void clearReading() => $_clearField(3);
  @$pb.TagNumber(3)
  Reading ensureReading() => $_ensure(2);

  /// How long ago its pressure jumped from off a tyre (under 5 psi) to on
  /// one (10 psi or more): it was just screwed onto a valve. Absent if not
  /// seen since the service started. The heard list puts the ones fitted in
  /// the last ten minutes first.
  @$pb.TagNumber(4)
  $fixnum.Int64 get fittedAgeMs => $_getI64(3);
  @$pb.TagNumber(4)
  set fittedAgeMs($fixnum.Int64 value) => $_setInt64(3, value);
  @$pb.TagNumber(4)
  $core.bool hasFittedAgeMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearFittedAgeMs() => $_clearField(4);
}

/// A device that looks like a tyre sensor whose readings this service
/// can't decode (the ITPMS chip with company ID 0x0969).
class UnsupportedSensor extends $pb.GeneratedMessage {
  factory UnsupportedSensor({
    $core.String? address,
    $core.String? family,
    $core.String? detail,
    $fixnum.Int64? ageMs,
  }) {
    final result = UnsupportedSensor._();
    if (address != null) result.address = address;
    if (family != null) result.family = family;
    if (detail != null) result.detail = detail;
    if (ageMs != null) result.ageMs = ageMs;
    return result;
  }

  UnsupportedSensor._();

  factory UnsupportedSensor.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      UnsupportedSensor()..mergeFromBuffer(data, registry);
  factory UnsupportedSensor.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      UnsupportedSensor()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'UnsupportedSensor',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'f250.tpms.v1'),
      createEmptyInstance: UnsupportedSensor.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'address')
    ..aOS(2, _omitFieldNames ? '' : 'family')
    ..aOS(3, _omitFieldNames ? '' : 'detail')
    ..a<$fixnum.Int64>(4, _omitFieldNames ? '' : 'ageMs', $pb.PbFieldType.OU6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UnsupportedSensor clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UnsupportedSensor copyWith(void Function(UnsupportedSensor) updates) =>
      super.copyWith((message) => updates(message as UnsupportedSensor))
          as UnsupportedSensor;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use UnsupportedSensor() / UnsupportedSensor.new instead')
  static UnsupportedSensor create() => UnsupportedSensor._();
  static $pb.GeneratedMessage $_createMessage() => UnsupportedSensor._();
  @$core.override
  UnsupportedSensor createEmptyInstance() => UnsupportedSensor._();
  @$core.pragma('dart2js:noInline')
  static UnsupportedSensor getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<UnsupportedSensor>(
          UnsupportedSensor.$_createMessage);
  static UnsupportedSensor? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get address => $_getSZ(0);
  @$pb.TagNumber(1)
  set address($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasAddress() => $_has(0);
  @$pb.TagNumber(1)
  void clearAddress() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get family => $_getSZ(1);
  @$pb.TagNumber(2)
  set family($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasFamily() => $_has(1);
  @$pb.TagNumber(2)
  void clearFamily() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get detail => $_getSZ(2);
  @$pb.TagNumber(3)
  set detail($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasDetail() => $_has(2);
  @$pb.TagNumber(3)
  void clearDetail() => $_clearField(3);

  @$pb.TagNumber(4)
  $fixnum.Int64 get ageMs => $_getI64(3);
  @$pb.TagNumber(4)
  set ageMs($fixnum.Int64 value) => $_setInt64(3, value);
  @$pb.TagNumber(4)
  $core.bool hasAgeMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearAgeMs() => $_clearField(4);
}

class Alert extends $pb.GeneratedMessage {
  factory Alert({
    AlertLevel? level,
    AlertKind? kind,
    Position? position,
    $core.double? pressureKpa,
    $core.double? targetKpa,
    $core.double? temperatureC,
    $fixnum.Int64? ageMs,
    $core.double? rateKpaPerMin,
    $core.double? batteryV,
  }) {
    final result = Alert._();
    if (level != null) result.level = level;
    if (kind != null) result.kind = kind;
    if (position != null) result.position = position;
    if (pressureKpa != null) result.pressureKpa = pressureKpa;
    if (targetKpa != null) result.targetKpa = targetKpa;
    if (temperatureC != null) result.temperatureC = temperatureC;
    if (ageMs != null) result.ageMs = ageMs;
    if (rateKpaPerMin != null) result.rateKpaPerMin = rateKpaPerMin;
    if (batteryV != null) result.batteryV = batteryV;
    return result;
  }

  Alert._();

  factory Alert.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Alert()..mergeFromBuffer(data, registry);
  factory Alert.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Alert()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Alert',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'f250.tpms.v1'),
      createEmptyInstance: Alert.$_createMessage)
    ..aE<AlertLevel>(1, _omitFieldNames ? '' : 'level',
        enumValues: AlertLevel.values)
    ..aE<AlertKind>(2, _omitFieldNames ? '' : 'kind',
        enumValues: AlertKind.values)
    ..aE<Position>(3, _omitFieldNames ? '' : 'position',
        enumValues: Position.values)
    ..aD(4, _omitFieldNames ? '' : 'pressureKpa')
    ..aD(5, _omitFieldNames ? '' : 'targetKpa')
    ..aD(6, _omitFieldNames ? '' : 'temperatureC')
    ..a<$fixnum.Int64>(7, _omitFieldNames ? '' : 'ageMs', $pb.PbFieldType.OU6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..aD(8, _omitFieldNames ? '' : 'rateKpaPerMin')
    ..aD(9, _omitFieldNames ? '' : 'batteryV')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Alert clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Alert copyWith(void Function(Alert) updates) =>
      super.copyWith((message) => updates(message as Alert)) as Alert;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Alert() / Alert.new instead')
  static Alert create() => Alert._();
  static $pb.GeneratedMessage $_createMessage() => Alert._();
  @$core.override
  Alert createEmptyInstance() => Alert._();
  @$core.pragma('dart2js:noInline')
  static Alert getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Alert>(Alert.$_createMessage);
  static Alert? _defaultInstance;

  @$pb.TagNumber(1)
  AlertLevel get level => $_getN(0);
  @$pb.TagNumber(1)
  set level(AlertLevel value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasLevel() => $_has(0);
  @$pb.TagNumber(1)
  void clearLevel() => $_clearField(1);

  @$pb.TagNumber(2)
  AlertKind get kind => $_getN(1);
  @$pb.TagNumber(2)
  set kind(AlertKind value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasKind() => $_has(1);
  @$pb.TagNumber(2)
  void clearKind() => $_clearField(2);

  @$pb.TagNumber(3)
  Position get position => $_getN(2);
  @$pb.TagNumber(3)
  set position(Position value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasPosition() => $_has(2);
  @$pb.TagNumber(3)
  void clearPosition() => $_clearField(3);

  /// The values behind it; zero where they don't apply.
  @$pb.TagNumber(4)
  $core.double get pressureKpa => $_getN(3);
  @$pb.TagNumber(4)
  set pressureKpa($core.double value) => $_setDouble(3, value);
  @$pb.TagNumber(4)
  $core.bool hasPressureKpa() => $_has(3);
  @$pb.TagNumber(4)
  void clearPressureKpa() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.double get targetKpa => $_getN(4);
  @$pb.TagNumber(5)
  set targetKpa($core.double value) => $_setDouble(4, value);
  @$pb.TagNumber(5)
  $core.bool hasTargetKpa() => $_has(4);
  @$pb.TagNumber(5)
  void clearTargetKpa() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.double get temperatureC => $_getN(5);
  @$pb.TagNumber(6)
  set temperatureC($core.double value) => $_setDouble(5, value);
  @$pb.TagNumber(6)
  $core.bool hasTemperatureC() => $_has(5);
  @$pb.TagNumber(6)
  void clearTemperatureC() => $_clearField(6);

  @$pb.TagNumber(7)
  $fixnum.Int64 get ageMs => $_getI64(6);
  @$pb.TagNumber(7)
  set ageMs($fixnum.Int64 value) => $_setInt64(6, value);
  @$pb.TagNumber(7)
  $core.bool hasAgeMs() => $_has(6);
  @$pb.TagNumber(7)
  void clearAgeMs() => $_clearField(7);

  /// Fast leak: the fall, kPa per minute.
  @$pb.TagNumber(8)
  $core.double get rateKpaPerMin => $_getN(7);
  @$pb.TagNumber(8)
  set rateKpaPerMin($core.double value) => $_setDouble(7, value);
  @$pb.TagNumber(8)
  $core.bool hasRateKpaPerMin() => $_has(7);
  @$pb.TagNumber(8)
  void clearRateKpaPerMin() => $_clearField(8);

  @$pb.TagNumber(9)
  $core.double get batteryV => $_getN(8);
  @$pb.TagNumber(9)
  set batteryV($core.double value) => $_setDouble(8, value);
  @$pb.TagNumber(9)
  $core.bool hasBatteryV() => $_has(8);
  @$pb.TagNumber(9)
  void clearBatteryV() => $_clearField(9);
}

class TpmsStatus extends $pb.GeneratedMessage {
  factory TpmsStatus({
    $core.bool? available,
    $core.String? detail,
    $core.bool? simulated,
    $core.String? adapter,
    $core.bool? trailerHitched,
    $core.Iterable<Tyre>? tyres,
    $core.Iterable<HeardSensor>? heard,
    $core.Iterable<UnsupportedSensor>? unsupported,
    $core.Iterable<Alert>? alerts,
    $core.bool? exampleLimits,
  }) {
    final result = TpmsStatus._();
    if (available != null) result.available = available;
    if (detail != null) result.detail = detail;
    if (simulated != null) result.simulated = simulated;
    if (adapter != null) result.adapter = adapter;
    if (trailerHitched != null) result.trailerHitched = trailerHitched;
    if (tyres != null) result.tyres.addAll(tyres);
    if (heard != null) result.heard.addAll(heard);
    if (unsupported != null) result.unsupported.addAll(unsupported);
    if (alerts != null) result.alerts.addAll(alerts);
    if (exampleLimits != null) result.exampleLimits = exampleLimits;
    return result;
  }

  TpmsStatus._();

  factory TpmsStatus.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      TpmsStatus()..mergeFromBuffer(data, registry);
  factory TpmsStatus.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      TpmsStatus()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'TpmsStatus',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'f250.tpms.v1'),
      createEmptyInstance: TpmsStatus.$_createMessage)
    ..aOB(1, _omitFieldNames ? '' : 'available')
    ..aOS(2, _omitFieldNames ? '' : 'detail')
    ..aOB(3, _omitFieldNames ? '' : 'simulated')
    ..aOS(4, _omitFieldNames ? '' : 'adapter')
    ..aOB(5, _omitFieldNames ? '' : 'trailerHitched')
    ..pPM<Tyre>(6, _omitFieldNames ? '' : 'tyres',
        subBuilder: Tyre.$_createMessage)
    ..pPM<HeardSensor>(7, _omitFieldNames ? '' : 'heard',
        subBuilder: HeardSensor.$_createMessage)
    ..pPM<UnsupportedSensor>(8, _omitFieldNames ? '' : 'unsupported',
        subBuilder: UnsupportedSensor.$_createMessage)
    ..pPM<Alert>(9, _omitFieldNames ? '' : 'alerts',
        subBuilder: Alert.$_createMessage)
    ..aOB(10, _omitFieldNames ? '' : 'exampleLimits')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TpmsStatus clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TpmsStatus copyWith(void Function(TpmsStatus) updates) =>
      super.copyWith((message) => updates(message as TpmsStatus)) as TpmsStatus;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use TpmsStatus() / TpmsStatus.new instead')
  static TpmsStatus create() => TpmsStatus._();
  static $pb.GeneratedMessage $_createMessage() => TpmsStatus._();
  @$core.override
  TpmsStatus createEmptyInstance() => TpmsStatus._();
  @$core.pragma('dart2js:noInline')
  static TpmsStatus getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<TpmsStatus>(TpmsStatus.$_createMessage);
  static TpmsStatus? _defaultInstance;

  /// The service is listening. `detail` says why not.
  @$pb.TagNumber(1)
  $core.bool get available => $_getBF(0);
  @$pb.TagNumber(1)
  set available($core.bool value) => $_setBool(0, value);
  @$pb.TagNumber(1)
  $core.bool hasAvailable() => $_has(0);
  @$pb.TagNumber(1)
  void clearAvailable() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get detail => $_getSZ(1);
  @$pb.TagNumber(2)
  set detail($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasDetail() => $_has(1);
  @$pb.TagNumber(2)
  void clearDetail() => $_clearField(2);

  /// Made-up sensors (--simulate): the screen says so.
  @$pb.TagNumber(3)
  $core.bool get simulated => $_getBF(2);
  @$pb.TagNumber(3)
  set simulated($core.bool value) => $_setBool(2, value);
  @$pb.TagNumber(3)
  $core.bool hasSimulated() => $_has(2);
  @$pb.TagNumber(3)
  void clearSimulated() => $_clearField(3);

  /// The Bluetooth adapter listened on ("hci1").
  @$pb.TagNumber(4)
  $core.String get adapter => $_getSZ(3);
  @$pb.TagNumber(4)
  set adapter($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasAdapter() => $_has(3);
  @$pb.TagNumber(4)
  void clearAdapter() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.bool get trailerHitched => $_getBF(4);
  @$pb.TagNumber(5)
  set trailerHitched($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasTrailerHitched() => $_has(4);
  @$pb.TagNumber(5)
  void clearTrailerHitched() => $_clearField(5);

  /// Every position, the trailer's too; the dashboard hides the trailer's
  /// when it isn't hitched.
  @$pb.TagNumber(6)
  $pb.PbList<Tyre> get tyres => $_getList(5);

  @$pb.TagNumber(7)
  $pb.PbList<HeardSensor> get heard => $_getList(6);

  @$pb.TagNumber(8)
  $pb.PbList<UnsupportedSensor> get unsupported => $_getList(7);

  /// Critical first. None for the trailer when it isn't hitched.
  @$pb.TagNumber(9)
  $pb.PbList<Alert> get alerts => $_getList(8);

  /// No limits file: the limits are the built-in examples, not the placard.
  @$pb.TagNumber(10)
  $core.bool get exampleLimits => $_getBF(9);
  @$pb.TagNumber(10)
  set exampleLimits($core.bool value) => $_setBool(9, value);
  @$pb.TagNumber(10)
  $core.bool hasExampleLimits() => $_has(9);
  @$pb.TagNumber(10)
  void clearExampleLimits() => $_clearField(10);
}

class WatchTpmsRequest extends $pb.GeneratedMessage {
  factory WatchTpmsRequest() => WatchTpmsRequest._();

  WatchTpmsRequest._();

  factory WatchTpmsRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      WatchTpmsRequest()..mergeFromBuffer(data, registry);
  factory WatchTpmsRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      WatchTpmsRequest()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WatchTpmsRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'f250.tpms.v1'),
      createEmptyInstance: WatchTpmsRequest.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WatchTpmsRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WatchTpmsRequest copyWith(void Function(WatchTpmsRequest) updates) =>
      super.copyWith((message) => updates(message as WatchTpmsRequest))
          as WatchTpmsRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use WatchTpmsRequest() / WatchTpmsRequest.new instead')
  static WatchTpmsRequest create() => WatchTpmsRequest._();
  static $pb.GeneratedMessage $_createMessage() => WatchTpmsRequest._();
  @$core.override
  WatchTpmsRequest createEmptyInstance() => WatchTpmsRequest._();
  @$core.pragma('dart2js:noInline')
  static WatchTpmsRequest getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<WatchTpmsRequest>(
          WatchTpmsRequest.$_createMessage);
  static WatchTpmsRequest? _defaultInstance;
}

class WatchTpmsResponse extends $pb.GeneratedMessage {
  factory WatchTpmsResponse({
    TpmsStatus? status,
  }) {
    final result = WatchTpmsResponse._();
    if (status != null) result.status = status;
    return result;
  }

  WatchTpmsResponse._();

  factory WatchTpmsResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      WatchTpmsResponse()..mergeFromBuffer(data, registry);
  factory WatchTpmsResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      WatchTpmsResponse()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WatchTpmsResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'f250.tpms.v1'),
      createEmptyInstance: WatchTpmsResponse.$_createMessage)
    ..aOM<TpmsStatus>(1, _omitFieldNames ? '' : 'status',
        subBuilder: TpmsStatus.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WatchTpmsResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WatchTpmsResponse copyWith(void Function(WatchTpmsResponse) updates) =>
      super.copyWith((message) => updates(message as WatchTpmsResponse))
          as WatchTpmsResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use WatchTpmsResponse() / WatchTpmsResponse.new instead')
  static WatchTpmsResponse create() => WatchTpmsResponse._();
  static $pb.GeneratedMessage $_createMessage() => WatchTpmsResponse._();
  @$core.override
  WatchTpmsResponse createEmptyInstance() => WatchTpmsResponse._();
  @$core.pragma('dart2js:noInline')
  static WatchTpmsResponse getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<WatchTpmsResponse>(
          WatchTpmsResponse.$_createMessage);
  static WatchTpmsResponse? _defaultInstance;

  @$pb.TagNumber(1)
  TpmsStatus get status => $_getN(0);
  @$pb.TagNumber(1)
  set status(TpmsStatus value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasStatus() => $_has(0);
  @$pb.TagNumber(1)
  void clearStatus() => $_clearField(1);
  @$pb.TagNumber(1)
  TpmsStatus ensureStatus() => $_ensure(0);
}

class BindSensorRequest extends $pb.GeneratedMessage {
  factory BindSensorRequest({
    Position? position,
    $core.String? sensorId,
  }) {
    final result = BindSensorRequest._();
    if (position != null) result.position = position;
    if (sensorId != null) result.sensorId = sensorId;
    return result;
  }

  BindSensorRequest._();

  factory BindSensorRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      BindSensorRequest()..mergeFromBuffer(data, registry);
  factory BindSensorRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      BindSensorRequest()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'BindSensorRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'f250.tpms.v1'),
      createEmptyInstance: BindSensorRequest.$_createMessage)
    ..aE<Position>(1, _omitFieldNames ? '' : 'position',
        enumValues: Position.values)
    ..aOS(2, _omitFieldNames ? '' : 'sensorId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BindSensorRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BindSensorRequest copyWith(void Function(BindSensorRequest) updates) =>
      super.copyWith((message) => updates(message as BindSensorRequest))
          as BindSensorRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use BindSensorRequest() / BindSensorRequest.new instead')
  static BindSensorRequest create() => BindSensorRequest._();
  static $pb.GeneratedMessage $_createMessage() => BindSensorRequest._();
  @$core.override
  BindSensorRequest createEmptyInstance() => BindSensorRequest._();
  @$core.pragma('dart2js:noInline')
  static BindSensorRequest getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<BindSensorRequest>(
          BindSensorRequest.$_createMessage);
  static BindSensorRequest? _defaultInstance;

  @$pb.TagNumber(1)
  Position get position => $_getN(0);
  @$pb.TagNumber(1)
  set position(Position value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasPosition() => $_has(0);
  @$pb.TagNumber(1)
  void clearPosition() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get sensorId => $_getSZ(1);
  @$pb.TagNumber(2)
  set sensorId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSensorId() => $_has(1);
  @$pb.TagNumber(2)
  void clearSensorId() => $_clearField(2);
}

class BindSensorResponse extends $pb.GeneratedMessage {
  factory BindSensorResponse() => BindSensorResponse._();

  BindSensorResponse._();

  factory BindSensorResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      BindSensorResponse()..mergeFromBuffer(data, registry);
  factory BindSensorResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      BindSensorResponse()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'BindSensorResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'f250.tpms.v1'),
      createEmptyInstance: BindSensorResponse.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BindSensorResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BindSensorResponse copyWith(void Function(BindSensorResponse) updates) =>
      super.copyWith((message) => updates(message as BindSensorResponse))
          as BindSensorResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use BindSensorResponse() / BindSensorResponse.new instead')
  static BindSensorResponse create() => BindSensorResponse._();
  static $pb.GeneratedMessage $_createMessage() => BindSensorResponse._();
  @$core.override
  BindSensorResponse createEmptyInstance() => BindSensorResponse._();
  @$core.pragma('dart2js:noInline')
  static BindSensorResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<BindSensorResponse>(
          BindSensorResponse.$_createMessage);
  static BindSensorResponse? _defaultInstance;
}

class SetTrailerHitchedRequest extends $pb.GeneratedMessage {
  factory SetTrailerHitchedRequest({
    $core.bool? hitched,
  }) {
    final result = SetTrailerHitchedRequest._();
    if (hitched != null) result.hitched = hitched;
    return result;
  }

  SetTrailerHitchedRequest._();

  factory SetTrailerHitchedRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SetTrailerHitchedRequest()..mergeFromBuffer(data, registry);
  factory SetTrailerHitchedRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SetTrailerHitchedRequest()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SetTrailerHitchedRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'f250.tpms.v1'),
      createEmptyInstance: SetTrailerHitchedRequest.$_createMessage)
    ..aOB(1, _omitFieldNames ? '' : 'hitched')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetTrailerHitchedRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetTrailerHitchedRequest copyWith(
          void Function(SetTrailerHitchedRequest) updates) =>
      super.copyWith((message) => updates(message as SetTrailerHitchedRequest))
          as SetTrailerHitchedRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated(
      'Use SetTrailerHitchedRequest() / SetTrailerHitchedRequest.new instead')
  static SetTrailerHitchedRequest create() => SetTrailerHitchedRequest._();
  static $pb.GeneratedMessage $_createMessage() => SetTrailerHitchedRequest._();
  @$core.override
  SetTrailerHitchedRequest createEmptyInstance() =>
      SetTrailerHitchedRequest._();
  @$core.pragma('dart2js:noInline')
  static SetTrailerHitchedRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SetTrailerHitchedRequest>(
          SetTrailerHitchedRequest.$_createMessage);
  static SetTrailerHitchedRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.bool get hitched => $_getBF(0);
  @$pb.TagNumber(1)
  set hitched($core.bool value) => $_setBool(0, value);
  @$pb.TagNumber(1)
  $core.bool hasHitched() => $_has(0);
  @$pb.TagNumber(1)
  void clearHitched() => $_clearField(1);
}

class SetTrailerHitchedResponse extends $pb.GeneratedMessage {
  factory SetTrailerHitchedResponse() => SetTrailerHitchedResponse._();

  SetTrailerHitchedResponse._();

  factory SetTrailerHitchedResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SetTrailerHitchedResponse()..mergeFromBuffer(data, registry);
  factory SetTrailerHitchedResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SetTrailerHitchedResponse()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SetTrailerHitchedResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'f250.tpms.v1'),
      createEmptyInstance: SetTrailerHitchedResponse.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetTrailerHitchedResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetTrailerHitchedResponse copyWith(
          void Function(SetTrailerHitchedResponse) updates) =>
      super.copyWith((message) => updates(message as SetTrailerHitchedResponse))
          as SetTrailerHitchedResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated(
      'Use SetTrailerHitchedResponse() / SetTrailerHitchedResponse.new instead')
  static SetTrailerHitchedResponse create() => SetTrailerHitchedResponse._();
  static $pb.GeneratedMessage $_createMessage() =>
      SetTrailerHitchedResponse._();
  @$core.override
  SetTrailerHitchedResponse createEmptyInstance() =>
      SetTrailerHitchedResponse._();
  @$core.pragma('dart2js:noInline')
  static SetTrailerHitchedResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SetTrailerHitchedResponse>(
          SetTrailerHitchedResponse.$_createMessage);
  static SetTrailerHitchedResponse? _defaultInstance;
}

const $core.bool _omitFieldNames =
    $core.bool.fromEnvironment('protobuf.omit_field_names');
const $core.bool _omitMessageNames =
    $core.bool.fromEnvironment('protobuf.omit_message_names');
