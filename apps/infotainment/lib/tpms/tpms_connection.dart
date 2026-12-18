import '../data/gateway_connection.dart';
import 'tpms_connection_stub.dart' if (dart.library.io) 'grpc_tpms_source.dart' as impl;
import 'tpms_state.dart';

/// services/tpms's API over gRPC at [endpoint] (ADR-0057). Not available on
/// the web build (no sockets): throws UnsupportedError there.
TpmsSource connectTpms(GatewayEndpoint endpoint) => impl.createGrpcTpmsSource(endpoint);
