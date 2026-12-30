import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:async';

import 'package:teqbae_task/features/dashboard/presentation/widgets/info_tile.dart';
import 'package:teqbae_task/core/connectivity/network_monitor.dart';
import 'package:teqbae_task/core/location/location_service.dart';
import 'package:teqbae_task/features/attendance/data/sync_service.dart';

class FakeNetworkMonitor implements NetworkMonitor {
  FakeNetworkMonitor({this.online = true});

  bool online;
  final _changes = StreamController<bool>.broadcast();

  void change(bool value) {
    online = value;
    _changes.add(value);
  }

  @override
  Future<bool> hasNetwork() async => online;

  @override
  Stream<bool> get onChanged => _changes.stream;
}

class FakeSyncService implements SyncService {
  int calls = 0;
  Future<SyncResult> Function() onSync = () async => const SyncResult();

  @override
  Future<SyncResult> sync() {
    calls++;
    return onSync();
  }

  @override
  Future<void> refreshHistory(Iterable<String> months) async {}
}

class FakeLocationService implements LocationService {
  FakeLocationService(this.result);

  LocationResult result;
  int calls = 0;
  final openedSettings = <String>[];

  @override
  Future<LocationResult> getCurrentLocation() async {
    calls++;
    return result;
  }

  @override
  Future<bool> openAppSettings() async {
    openedSettings.add('app');
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    openedSettings.add('location');
    return true;
  }
}

/// The attendance button.
Finder findButton(String label) => find.widgetWithText(FilledButton, label);

/// The status tile on the dashboard.
Finder findStatus(String status) => find.widgetWithText(InfoTile, status);
