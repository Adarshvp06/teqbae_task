import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Reports whether the phone has a network connection.
///
/// That does not prove the server can be reached, so this only decides when to
/// try. The result of the request itself decides what happened.
abstract interface class NetworkMonitor {
  Future<bool> hasNetwork();

  Stream<bool> get onChanged;
}

class ConnectivityNetworkMonitor implements NetworkMonitor {
  final _connectivity = Connectivity();

  @override
  Future<bool> hasNetwork() async =>
      _isConnected(await _connectivity.checkConnectivity());

  @override
  Stream<bool> get onChanged =>
      _connectivity.onConnectivityChanged.map(_isConnected);

  static bool _isConnected(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);
}

final networkMonitorProvider = Provider<NetworkMonitor>(
  (ref) => ConnectivityNetworkMonitor(),
);
