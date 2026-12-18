// This is a generated file - do not edit.
//
// Generated from f250/tpms/v1/tpms.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports
// ignore_for_file: unused_import

import 'dart:convert' as $convert;
import 'dart:core' as $core;
import 'dart:typed_data' as $typed_data;

@$core.Deprecated('Use positionDescriptor instead')
const Position$json = {
  '1': 'Position',
  '2': [
    {'1': 'POSITION_UNSPECIFIED', '2': 0},
    {'1': 'POSITION_TRUCK_LF', '2': 1},
    {'1': 'POSITION_TRUCK_RF', '2': 2},
    {'1': 'POSITION_TRUCK_LR', '2': 3},
    {'1': 'POSITION_TRUCK_RR', '2': 4},
    {'1': 'POSITION_TRAILER_FL', '2': 6},
    {'1': 'POSITION_TRAILER_FR', '2': 7},
    {'1': 'POSITION_TRAILER_RL', '2': 8},
    {'1': 'POSITION_TRAILER_RR', '2': 9},
  ],
  '4': [
    {'1': 5, '2': 5},
  ],
  '5': ['POSITION_TRUCK_SPARE'],
};

/// Descriptor for `Position`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List positionDescriptor = $convert.base64Decode(
    'CghQb3NpdGlvbhIYChRQT1NJVElPTl9VTlNQRUNJRklFRBAAEhUKEVBPU0lUSU9OX1RSVUNLX0'
    'xGEAESFQoRUE9TSVRJT05fVFJVQ0tfUkYQAhIVChFQT1NJVElPTl9UUlVDS19MUhADEhUKEVBP'
    'U0lUSU9OX1RSVUNLX1JSEAQSFwoTUE9TSVRJT05fVFJBSUxFUl9GTBAGEhcKE1BPU0lUSU9OX1'
    'RSQUlMRVJfRlIQBxIXChNQT1NJVElPTl9UUkFJTEVSX1JMEAgSFwoTUE9TSVRJT05fVFJBSUxF'
    'Ul9SUhAJIgQIBRAFKhRQT1NJVElPTl9UUlVDS19TUEFSRQ==');

@$core.Deprecated('Use provenanceDescriptor instead')
const Provenance$json = {
  '1': 'Provenance',
  '2': [
    {'1': 'PROVENANCE_UNSPECIFIED', '2': 0},
    {'1': 'PROVENANCE_IMPORTED_UNVERIFIED', '2': 1},
    {'1': 'PROVENANCE_VERIFIED_ON_TRUCK', '2': 2},
  ],
};

/// Descriptor for `Provenance`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List provenanceDescriptor = $convert.base64Decode(
    'CgpQcm92ZW5hbmNlEhoKFlBST1ZFTkFOQ0VfVU5TUEVDSUZJRUQQABIiCh5QUk9WRU5BTkNFX0'
    'lNUE9SVEVEX1VOVkVSSUZJRUQQARIgChxQUk9WRU5BTkNFX1ZFUklGSUVEX09OX1RSVUNLEAI=');

@$core.Deprecated('Use tyreStateDescriptor instead')
const TyreState$json = {
  '1': 'TyreState',
  '2': [
    {'1': 'TYRE_STATE_UNSPECIFIED', '2': 0},
    {'1': 'TYRE_STATE_NO_SENSOR', '2': 1},
    {'1': 'TYRE_STATE_WAITING', '2': 2},
    {'1': 'TYRE_STATE_OK', '2': 3},
    {'1': 'TYRE_STATE_LOW', '2': 4},
    {'1': 'TYRE_STATE_HIGH', '2': 5},
    {'1': 'TYRE_STATE_HOT', '2': 6},
    {'1': 'TYRE_STATE_FAST_LEAK', '2': 7},
    {'1': 'TYRE_STATE_STALE', '2': 8},
  ],
};

/// Descriptor for `TyreState`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List tyreStateDescriptor = $convert.base64Decode(
    'CglUeXJlU3RhdGUSGgoWVFlSRV9TVEFURV9VTlNQRUNJRklFRBAAEhgKFFRZUkVfU1RBVEVfTk'
    '9fU0VOU09SEAESFgoSVFlSRV9TVEFURV9XQUlUSU5HEAISEQoNVFlSRV9TVEFURV9PSxADEhIK'
    'DlRZUkVfU1RBVEVfTE9XEAQSEwoPVFlSRV9TVEFURV9ISUdIEAUSEgoOVFlSRV9TVEFURV9IT1'
    'QQBhIYChRUWVJFX1NUQVRFX0ZBU1RfTEVBSxAHEhQKEFRZUkVfU1RBVEVfU1RBTEUQCA==');

@$core.Deprecated('Use alertLevelDescriptor instead')
const AlertLevel$json = {
  '1': 'AlertLevel',
  '2': [
    {'1': 'ALERT_LEVEL_UNSPECIFIED', '2': 0},
    {'1': 'ALERT_LEVEL_ADVISORY', '2': 1},
    {'1': 'ALERT_LEVEL_CRITICAL', '2': 2},
  ],
};

/// Descriptor for `AlertLevel`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List alertLevelDescriptor = $convert.base64Decode(
    'CgpBbGVydExldmVsEhsKF0FMRVJUX0xFVkVMX1VOU1BFQ0lGSUVEEAASGAoUQUxFUlRfTEVWRU'
    'xfQURWSVNPUlkQARIYChRBTEVSVF9MRVZFTF9DUklUSUNBTBAC');

@$core.Deprecated('Use alertKindDescriptor instead')
const AlertKind$json = {
  '1': 'AlertKind',
  '2': [
    {'1': 'ALERT_KIND_UNSPECIFIED', '2': 0},
    {'1': 'ALERT_KIND_LOW', '2': 1},
    {'1': 'ALERT_KIND_HIGH', '2': 2},
    {'1': 'ALERT_KIND_HOT', '2': 3},
    {'1': 'ALERT_KIND_FAST_LEAK', '2': 4},
    {'1': 'ALERT_KIND_NOT_HEARD', '2': 5},
    {'1': 'ALERT_KIND_LOW_BATTERY', '2': 6},
  ],
};

/// Descriptor for `AlertKind`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List alertKindDescriptor = $convert.base64Decode(
    'CglBbGVydEtpbmQSGgoWQUxFUlRfS0lORF9VTlNQRUNJRklFRBAAEhIKDkFMRVJUX0tJTkRfTE'
    '9XEAESEwoPQUxFUlRfS0lORF9ISUdIEAISEgoOQUxFUlRfS0lORF9IT1QQAxIYChRBTEVSVF9L'
    'SU5EX0ZBU1RfTEVBSxAEEhgKFEFMRVJUX0tJTkRfTk9UX0hFQVJEEAUSGgoWQUxFUlRfS0lORF'
    '9MT1dfQkFUVEVSWRAG');

@$core.Deprecated('Use readingDescriptor instead')
const Reading$json = {
  '1': 'Reading',
  '2': [
    {'1': 'pressure_kpa', '3': 1, '4': 1, '5': 1, '10': 'pressureKpa'},
    {
      '1': 'temperature_c',
      '3': 2,
      '4': 1,
      '5': 1,
      '9': 0,
      '10': 'temperatureC',
      '17': true
    },
    {
      '1': 'battery_v',
      '3': 3,
      '4': 1,
      '5': 1,
      '9': 1,
      '10': 'batteryV',
      '17': true
    },
    {'1': 'age_ms', '3': 4, '4': 1, '5': 4, '10': 'ageMs'},
    {'1': 'rssi_dbm', '3': 5, '4': 1, '5': 17, '10': 'rssiDbm'},
    {'1': 'family', '3': 6, '4': 1, '5': 9, '10': 'family'},
    {
      '1': 'provenance',
      '3': 7,
      '4': 1,
      '5': 14,
      '6': '.f250.tpms.v1.Provenance',
      '10': 'provenance'
    },
  ],
  '8': [
    {'1': '_temperature_c'},
    {'1': '_battery_v'},
  ],
};

/// Descriptor for `Reading`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List readingDescriptor = $convert.base64Decode(
    'CgdSZWFkaW5nEiEKDHByZXNzdXJlX2twYRgBIAEoAVILcHJlc3N1cmVLcGESKAoNdGVtcGVyYX'
    'R1cmVfYxgCIAEoAUgAUgx0ZW1wZXJhdHVyZUOIAQESIAoJYmF0dGVyeV92GAMgASgBSAFSCGJh'
    'dHRlcnlWiAEBEhUKBmFnZV9tcxgEIAEoBFIFYWdlTXMSGQoIcnNzaV9kYm0YBSABKBFSB3Jzc2'
    'lEYm0SFgoGZmFtaWx5GAYgASgJUgZmYW1pbHkSOAoKcHJvdmVuYW5jZRgHIAEoDjIYLmYyNTAu'
    'dHBtcy52MS5Qcm92ZW5hbmNlUgpwcm92ZW5hbmNlQhAKDl90ZW1wZXJhdHVyZV9jQgwKCl9iYX'
    'R0ZXJ5X3Y=');

@$core.Deprecated('Use tyreDescriptor instead')
const Tyre$json = {
  '1': 'Tyre',
  '2': [
    {
      '1': 'position',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.f250.tpms.v1.Position',
      '10': 'position'
    },
    {'1': 'sensor_id', '3': 2, '4': 1, '5': 9, '10': 'sensorId'},
    {
      '1': 'reading',
      '3': 3,
      '4': 1,
      '5': 11,
      '6': '.f250.tpms.v1.Reading',
      '10': 'reading'
    },
    {
      '1': 'state',
      '3': 4,
      '4': 1,
      '5': 14,
      '6': '.f250.tpms.v1.TyreState',
      '10': 'state'
    },
    {'1': 'target_kpa', '3': 5, '4': 1, '5': 1, '10': 'targetKpa'},
    {'1': 'low_kpa', '3': 6, '4': 1, '5': 1, '10': 'lowKpa'},
    {'1': 'high_kpa', '3': 7, '4': 1, '5': 1, '10': 'highKpa'},
  ],
};

/// Descriptor for `Tyre`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List tyreDescriptor = $convert.base64Decode(
    'CgRUeXJlEjIKCHBvc2l0aW9uGAEgASgOMhYuZjI1MC50cG1zLnYxLlBvc2l0aW9uUghwb3NpdG'
    'lvbhIbCglzZW5zb3JfaWQYAiABKAlSCHNlbnNvcklkEi8KB3JlYWRpbmcYAyABKAsyFS5mMjUw'
    'LnRwbXMudjEuUmVhZGluZ1IHcmVhZGluZxItCgVzdGF0ZRgEIAEoDjIXLmYyNTAudHBtcy52MS'
    '5UeXJlU3RhdGVSBXN0YXRlEh0KCnRhcmdldF9rcGEYBSABKAFSCXRhcmdldEtwYRIXCgdsb3df'
    'a3BhGAYgASgBUgZsb3dLcGESGQoIaGlnaF9rcGEYByABKAFSB2hpZ2hLcGE=');

@$core.Deprecated('Use heardSensorDescriptor instead')
const HeardSensor$json = {
  '1': 'HeardSensor',
  '2': [
    {'1': 'sensor_id', '3': 1, '4': 1, '5': 9, '10': 'sensorId'},
    {'1': 'label', '3': 2, '4': 1, '5': 9, '10': 'label'},
    {
      '1': 'reading',
      '3': 3,
      '4': 1,
      '5': 11,
      '6': '.f250.tpms.v1.Reading',
      '10': 'reading'
    },
    {
      '1': 'fitted_age_ms',
      '3': 4,
      '4': 1,
      '5': 4,
      '9': 0,
      '10': 'fittedAgeMs',
      '17': true
    },
  ],
  '8': [
    {'1': '_fitted_age_ms'},
  ],
};

/// Descriptor for `HeardSensor`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List heardSensorDescriptor = $convert.base64Decode(
    'CgtIZWFyZFNlbnNvchIbCglzZW5zb3JfaWQYASABKAlSCHNlbnNvcklkEhQKBWxhYmVsGAIgAS'
    'gJUgVsYWJlbBIvCgdyZWFkaW5nGAMgASgLMhUuZjI1MC50cG1zLnYxLlJlYWRpbmdSB3JlYWRp'
    'bmcSJwoNZml0dGVkX2FnZV9tcxgEIAEoBEgAUgtmaXR0ZWRBZ2VNc4gBAUIQCg5fZml0dGVkX2'
    'FnZV9tcw==');

@$core.Deprecated('Use unsupportedSensorDescriptor instead')
const UnsupportedSensor$json = {
  '1': 'UnsupportedSensor',
  '2': [
    {'1': 'address', '3': 1, '4': 1, '5': 9, '10': 'address'},
    {'1': 'family', '3': 2, '4': 1, '5': 9, '10': 'family'},
    {'1': 'detail', '3': 3, '4': 1, '5': 9, '10': 'detail'},
    {'1': 'age_ms', '3': 4, '4': 1, '5': 4, '10': 'ageMs'},
  ],
};

/// Descriptor for `UnsupportedSensor`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List unsupportedSensorDescriptor = $convert.base64Decode(
    'ChFVbnN1cHBvcnRlZFNlbnNvchIYCgdhZGRyZXNzGAEgASgJUgdhZGRyZXNzEhYKBmZhbWlseR'
    'gCIAEoCVIGZmFtaWx5EhYKBmRldGFpbBgDIAEoCVIGZGV0YWlsEhUKBmFnZV9tcxgEIAEoBFIF'
    'YWdlTXM=');

@$core.Deprecated('Use alertDescriptor instead')
const Alert$json = {
  '1': 'Alert',
  '2': [
    {
      '1': 'level',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.f250.tpms.v1.AlertLevel',
      '10': 'level'
    },
    {
      '1': 'kind',
      '3': 2,
      '4': 1,
      '5': 14,
      '6': '.f250.tpms.v1.AlertKind',
      '10': 'kind'
    },
    {
      '1': 'position',
      '3': 3,
      '4': 1,
      '5': 14,
      '6': '.f250.tpms.v1.Position',
      '10': 'position'
    },
    {'1': 'pressure_kpa', '3': 4, '4': 1, '5': 1, '10': 'pressureKpa'},
    {'1': 'target_kpa', '3': 5, '4': 1, '5': 1, '10': 'targetKpa'},
    {'1': 'temperature_c', '3': 6, '4': 1, '5': 1, '10': 'temperatureC'},
    {'1': 'age_ms', '3': 7, '4': 1, '5': 4, '10': 'ageMs'},
    {'1': 'rate_kpa_per_min', '3': 8, '4': 1, '5': 1, '10': 'rateKpaPerMin'},
    {'1': 'battery_v', '3': 9, '4': 1, '5': 1, '10': 'batteryV'},
  ],
};

/// Descriptor for `Alert`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List alertDescriptor = $convert.base64Decode(
    'CgVBbGVydBIuCgVsZXZlbBgBIAEoDjIYLmYyNTAudHBtcy52MS5BbGVydExldmVsUgVsZXZlbB'
    'IrCgRraW5kGAIgASgOMhcuZjI1MC50cG1zLnYxLkFsZXJ0S2luZFIEa2luZBIyCghwb3NpdGlv'
    'bhgDIAEoDjIWLmYyNTAudHBtcy52MS5Qb3NpdGlvblIIcG9zaXRpb24SIQoMcHJlc3N1cmVfa3'
    'BhGAQgASgBUgtwcmVzc3VyZUtwYRIdCgp0YXJnZXRfa3BhGAUgASgBUgl0YXJnZXRLcGESIwoN'
    'dGVtcGVyYXR1cmVfYxgGIAEoAVIMdGVtcGVyYXR1cmVDEhUKBmFnZV9tcxgHIAEoBFIFYWdlTX'
    'MSJwoQcmF0ZV9rcGFfcGVyX21pbhgIIAEoAVINcmF0ZUtwYVBlck1pbhIbCgliYXR0ZXJ5X3YY'
    'CSABKAFSCGJhdHRlcnlW');

@$core.Deprecated('Use tpmsStatusDescriptor instead')
const TpmsStatus$json = {
  '1': 'TpmsStatus',
  '2': [
    {'1': 'available', '3': 1, '4': 1, '5': 8, '10': 'available'},
    {'1': 'detail', '3': 2, '4': 1, '5': 9, '10': 'detail'},
    {'1': 'simulated', '3': 3, '4': 1, '5': 8, '10': 'simulated'},
    {'1': 'adapter', '3': 4, '4': 1, '5': 9, '10': 'adapter'},
    {'1': 'trailer_hitched', '3': 5, '4': 1, '5': 8, '10': 'trailerHitched'},
    {
      '1': 'tyres',
      '3': 6,
      '4': 3,
      '5': 11,
      '6': '.f250.tpms.v1.Tyre',
      '10': 'tyres'
    },
    {
      '1': 'heard',
      '3': 7,
      '4': 3,
      '5': 11,
      '6': '.f250.tpms.v1.HeardSensor',
      '10': 'heard'
    },
    {
      '1': 'unsupported',
      '3': 8,
      '4': 3,
      '5': 11,
      '6': '.f250.tpms.v1.UnsupportedSensor',
      '10': 'unsupported'
    },
    {
      '1': 'alerts',
      '3': 9,
      '4': 3,
      '5': 11,
      '6': '.f250.tpms.v1.Alert',
      '10': 'alerts'
    },
    {'1': 'example_limits', '3': 10, '4': 1, '5': 8, '10': 'exampleLimits'},
  ],
};

/// Descriptor for `TpmsStatus`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List tpmsStatusDescriptor = $convert.base64Decode(
    'CgpUcG1zU3RhdHVzEhwKCWF2YWlsYWJsZRgBIAEoCFIJYXZhaWxhYmxlEhYKBmRldGFpbBgCIA'
    'EoCVIGZGV0YWlsEhwKCXNpbXVsYXRlZBgDIAEoCFIJc2ltdWxhdGVkEhgKB2FkYXB0ZXIYBCAB'
    'KAlSB2FkYXB0ZXISJwoPdHJhaWxlcl9oaXRjaGVkGAUgASgIUg50cmFpbGVySGl0Y2hlZBIoCg'
    'V0eXJlcxgGIAMoCzISLmYyNTAudHBtcy52MS5UeXJlUgV0eXJlcxIvCgVoZWFyZBgHIAMoCzIZ'
    'LmYyNTAudHBtcy52MS5IZWFyZFNlbnNvclIFaGVhcmQSQQoLdW5zdXBwb3J0ZWQYCCADKAsyHy'
    '5mMjUwLnRwbXMudjEuVW5zdXBwb3J0ZWRTZW5zb3JSC3Vuc3VwcG9ydGVkEisKBmFsZXJ0cxgJ'
    'IAMoCzITLmYyNTAudHBtcy52MS5BbGVydFIGYWxlcnRzEiUKDmV4YW1wbGVfbGltaXRzGAogAS'
    'gIUg1leGFtcGxlTGltaXRz');

@$core.Deprecated('Use watchTpmsRequestDescriptor instead')
const WatchTpmsRequest$json = {
  '1': 'WatchTpmsRequest',
};

/// Descriptor for `WatchTpmsRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List watchTpmsRequestDescriptor =
    $convert.base64Decode('ChBXYXRjaFRwbXNSZXF1ZXN0');

@$core.Deprecated('Use watchTpmsResponseDescriptor instead')
const WatchTpmsResponse$json = {
  '1': 'WatchTpmsResponse',
  '2': [
    {
      '1': 'status',
      '3': 1,
      '4': 1,
      '5': 11,
      '6': '.f250.tpms.v1.TpmsStatus',
      '10': 'status'
    },
  ],
};

/// Descriptor for `WatchTpmsResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List watchTpmsResponseDescriptor = $convert.base64Decode(
    'ChFXYXRjaFRwbXNSZXNwb25zZRIwCgZzdGF0dXMYASABKAsyGC5mMjUwLnRwbXMudjEuVHBtc1'
    'N0YXR1c1IGc3RhdHVz');

@$core.Deprecated('Use bindSensorRequestDescriptor instead')
const BindSensorRequest$json = {
  '1': 'BindSensorRequest',
  '2': [
    {
      '1': 'position',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.f250.tpms.v1.Position',
      '10': 'position'
    },
    {'1': 'sensor_id', '3': 2, '4': 1, '5': 9, '10': 'sensorId'},
  ],
};

/// Descriptor for `BindSensorRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List bindSensorRequestDescriptor = $convert.base64Decode(
    'ChFCaW5kU2Vuc29yUmVxdWVzdBIyCghwb3NpdGlvbhgBIAEoDjIWLmYyNTAudHBtcy52MS5Qb3'
    'NpdGlvblIIcG9zaXRpb24SGwoJc2Vuc29yX2lkGAIgASgJUghzZW5zb3JJZA==');

@$core.Deprecated('Use bindSensorResponseDescriptor instead')
const BindSensorResponse$json = {
  '1': 'BindSensorResponse',
};

/// Descriptor for `BindSensorResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List bindSensorResponseDescriptor =
    $convert.base64Decode('ChJCaW5kU2Vuc29yUmVzcG9uc2U=');

@$core.Deprecated('Use setTrailerHitchedRequestDescriptor instead')
const SetTrailerHitchedRequest$json = {
  '1': 'SetTrailerHitchedRequest',
  '2': [
    {'1': 'hitched', '3': 1, '4': 1, '5': 8, '10': 'hitched'},
  ],
};

/// Descriptor for `SetTrailerHitchedRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List setTrailerHitchedRequestDescriptor =
    $convert.base64Decode(
        'ChhTZXRUcmFpbGVySGl0Y2hlZFJlcXVlc3QSGAoHaGl0Y2hlZBgBIAEoCFIHaGl0Y2hlZA==');

@$core.Deprecated('Use setTrailerHitchedResponseDescriptor instead')
const SetTrailerHitchedResponse$json = {
  '1': 'SetTrailerHitchedResponse',
};

/// Descriptor for `SetTrailerHitchedResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List setTrailerHitchedResponseDescriptor =
    $convert.base64Decode('ChlTZXRUcmFpbGVySGl0Y2hlZFJlc3BvbnNl');
