// This is a generated file - do not edit.
//
// Generated from f250/tpms/v1/tpms.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports

import 'dart:async' as $async;
import 'dart:core' as $core;

import 'package:grpc/service_api.dart' as $grpc;
import 'package:protobuf/protobuf.dart' as $pb;

import 'tpms.pb.dart' as $0;

export 'tpms.pb.dart';

@$pb.GrpcServiceName('f250.tpms.v1.TpmsService')
class TpmsServiceClient extends $grpc.Client {
  /// The hostname for this service.
  static const $core.String defaultHost = '';

  /// OAuth scopes needed for the client.
  static const $core.List<$core.String> oauthScopes = [
    '',
  ];

  TpmsServiceClient(super.channel, {super.options, super.interceptors});

  /// The state now, then on every change (at least once a second while any
  /// reading's age is counting).
  $grpc.ResponseStream<$0.WatchTpmsResponse> watchTpms(
    $0.WatchTpmsRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createStreamingCall(
        _$watchTpms, $async.Stream.fromIterable([request]),
        options: options);
  }

  /// Puts a sensor on a wheel, or takes the wheel's sensor off (empty
  /// sensor_id). A sensor already on another wheel moves. Saved.
  $grpc.ResponseFuture<$0.BindSensorResponse> bindSensor(
    $0.BindSensorRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$bindSensor, request, options: options);
  }

  /// Shows and alerts on the trailer's tyres, or not. Saved.
  $grpc.ResponseFuture<$0.SetTrailerHitchedResponse> setTrailerHitched(
    $0.SetTrailerHitchedRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$setTrailerHitched, request, options: options);
  }

  // method descriptors

  static final _$watchTpms =
      $grpc.ClientMethod<$0.WatchTpmsRequest, $0.WatchTpmsResponse>(
          '/f250.tpms.v1.TpmsService/WatchTpms',
          ($0.WatchTpmsRequest value) => value.writeToBuffer(),
          $0.WatchTpmsResponse.fromBuffer);
  static final _$bindSensor =
      $grpc.ClientMethod<$0.BindSensorRequest, $0.BindSensorResponse>(
          '/f250.tpms.v1.TpmsService/BindSensor',
          ($0.BindSensorRequest value) => value.writeToBuffer(),
          $0.BindSensorResponse.fromBuffer);
  static final _$setTrailerHitched = $grpc.ClientMethod<
          $0.SetTrailerHitchedRequest, $0.SetTrailerHitchedResponse>(
      '/f250.tpms.v1.TpmsService/SetTrailerHitched',
      ($0.SetTrailerHitchedRequest value) => value.writeToBuffer(),
      $0.SetTrailerHitchedResponse.fromBuffer);
}

@$pb.GrpcServiceName('f250.tpms.v1.TpmsService')
abstract class TpmsServiceBase extends $grpc.Service {
  $core.String get $name => 'f250.tpms.v1.TpmsService';

  TpmsServiceBase() {
    $addMethod($grpc.ServiceMethod<$0.WatchTpmsRequest, $0.WatchTpmsResponse>(
        'WatchTpms',
        watchTpms_Pre,
        false,
        true,
        ($core.List<$core.int> value) => $0.WatchTpmsRequest.fromBuffer(value),
        ($0.WatchTpmsResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.BindSensorRequest, $0.BindSensorResponse>(
        'BindSensor',
        bindSensor_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.BindSensorRequest.fromBuffer(value),
        ($0.BindSensorResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.SetTrailerHitchedRequest,
            $0.SetTrailerHitchedResponse>(
        'SetTrailerHitched',
        setTrailerHitched_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.SetTrailerHitchedRequest.fromBuffer(value),
        ($0.SetTrailerHitchedResponse value) => value.writeToBuffer()));
  }

  $async.Stream<$0.WatchTpmsResponse> watchTpms_Pre($grpc.ServiceCall $call,
      $async.Future<$0.WatchTpmsRequest> $request) async* {
    yield* watchTpms($call, await $request);
  }

  $async.Stream<$0.WatchTpmsResponse> watchTpms(
      $grpc.ServiceCall call, $0.WatchTpmsRequest request);

  $async.Future<$0.BindSensorResponse> bindSensor_Pre($grpc.ServiceCall $call,
      $async.Future<$0.BindSensorRequest> $request) async {
    return bindSensor($call, await $request);
  }

  $async.Future<$0.BindSensorResponse> bindSensor(
      $grpc.ServiceCall call, $0.BindSensorRequest request);

  $async.Future<$0.SetTrailerHitchedResponse> setTrailerHitched_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.SetTrailerHitchedRequest> $request) async {
    return setTrailerHitched($call, await $request);
  }

  $async.Future<$0.SetTrailerHitchedResponse> setTrailerHitched(
      $grpc.ServiceCall call, $0.SetTrailerHitchedRequest request);
}
