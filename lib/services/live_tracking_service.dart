import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../core/map/map_config.dart';
import '../data/app_store.dart';
import '../models/geo_utils.dart';
import '../models/order.dart';
import 'location_service.dart';
import 'order_repository.dart';

class LiveTrackingService extends ChangeNotifier {
  LiveTrackingService._();
  static final instance = LiveTrackingService._();

  final Map<String, DateTime> _lastWriteAt = {};
  final Map<String, LatLng> _lastPoint = {};
  StreamSubscription<Position>? _positionSubscription;
  AppStore? _store;
  bool consentGiven = false;
  bool sharingEnabled = false;
  int get sharingCount => _sharingOrderIds.length;
  final Set<String> _sharingOrderIds = {};

  Future<bool> enable() async {
    final permission =
        await LocationService.instance.ensurePermission();
    if (permission != LocationPermissionResult.granted) return false;
    consentGiven = true;
    sharingEnabled = true;
    _syncOrders();
    notifyListeners();
    return true;
  }

  void start(AppStore store) {
    if (identical(_store, store)) {
      _syncOrders();
      return;
    }
    _store = store;
    store.addListener(_syncOrders);
    _syncOrders();
  }

  void stop() {
    _store?.removeListener(_syncOrders);
    _store = null;
    unawaited(_positionSubscription?.cancel());
    _positionSubscription = null;
    final ids = List<String>.from(_sharingOrderIds);
    _sharingOrderIds.clear();
    sharingEnabled = false;
    consentGiven = false;
    _lastWriteAt.clear();
    _lastPoint.clear();
    for (final id in ids) {
      unawaited(
        OrderRepository.instance.deleteLiveLocation(id).catchError((_) {}),
      );
    }
    notifyListeners();
  }

  void _syncOrders() {
    final store = _store;
    if (store == null) return;
    final riderUid = store.currentUserProfile?.uid;
    final ids = store.riderOrders
        .where((order) => order.status == OrderStatus.outForDelivery)
        .map((order) => order.id)
        .toSet();

    for (final id in List<String>.from(_sharingOrderIds)) {
      if (!ids.contains(id)) {
        unawaited(
          OrderRepository.instance.deleteLiveLocation(id).catchError((_) {}),
        );
      }
    }

    _sharingOrderIds
      ..clear()
      ..addAll(ids);

    if (!sharingEnabled || riderUid == null || ids.isEmpty) {
      unawaited(_positionSubscription?.cancel());
      _positionSubscription = null;
      notifyListeners();
      return;
    }

    if (_positionSubscription != null) return;
    _positionSubscription = LocationService.instance
        .positionStream(
          distanceFilter:
              MapConfig.liveLocationMinimumDistanceMeters.round(),
        )
        .listen(
          (position) => _writeCurrent(
            riderUid: riderUid,
            point: LatLng(position.latitude, position.longitude),
            accuracy: position.accuracy,
          ),
          onError: (_) {
            unawaited(_positionSubscription?.cancel());
            _positionSubscription = null;
            sharingEnabled = false;
            notifyListeners();
          },
        );
    notifyListeners();
  }

  Future<void> _writeCurrent({
    required String riderUid,
    required LatLng point,
    required double accuracy,
  }) async {
    final now = DateTime.now();
    for (final orderId in _sharingOrderIds) {
      final shouldWrite = shouldWriteLiveLocation(
        previousPoint: _lastPoint[orderId],
        nextPoint: point,
        previousWriteAt: _lastWriteAt[orderId],
        now: now,
        minimumInterval: MapConfig.liveLocationUpdateInterval,
        minimumDistanceMeters:
            MapConfig.liveLocationMinimumDistanceMeters,
      );
      if (!shouldWrite) continue;
      await OrderRepository.instance.updateLiveLocation(
        orderId: orderId,
        riderUid: riderUid,
        latitude: point.latitude,
        longitude: point.longitude,
        accuracy: accuracy,
      );
      _lastWriteAt[orderId] = now;
      _lastPoint[orderId] = point;
    }
  }
}
