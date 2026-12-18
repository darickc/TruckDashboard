import '../data/gateway_connection.dart';
import 'tpms_state.dart';

/// Web builds have no sockets; the browser preview uses SimulatedTpmsSource.
TpmsSource createGrpcTpmsSource(GatewayEndpoint endpoint) =>
    throw UnsupportedError('the tyre pressure service is not reachable from a web build');
