import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

enum LocationPermissionResult {
  granted,
  denied,
  deniedForever,
  serviceDisabled,
}

class LocationService {
  LocationService._();
  static final instance = LocationService._();

  Future<LocationPermissionResult> ensurePermission() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) return LocationPermissionResult.serviceDisabled;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      return LocationPermissionResult.deniedForever;
    }
    if (permission == LocationPermission.denied) {
      return LocationPermissionResult.denied;
    }
    if (permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always) {
      return LocationPermissionResult.granted;
    }
    return LocationPermissionResult.denied;
  }

  Future<LatLng?> currentPosition() async {
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 10),
      ),
    );
    return LatLng(position.latitude, position.longitude);
  }

  Stream<Position> positionStream({int distanceFilter = 25}) =>
      Geolocator.getPositionStream(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: distanceFilter,
        ),
      );

  Future<void> openAppSettings() => Geolocator.openAppSettings();
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();

  String failureMessage(LocationPermissionResult result) =>
      switch (result) {
        LocationPermissionResult.granted => '',
        LocationPermissionResult.denied =>
          'Location permission was denied. Location features will stay off.',
        LocationPermissionResult.deniedForever =>
          'Location permission is blocked. Open settings to enable it.',
        LocationPermissionResult.serviceDisabled =>
          'GPS is off. Turn on location services and try again.',
      };

  Future<bool> handleFailure(
    BuildContext context,
    LocationPermissionResult result,
  ) async {
    final message = failureMessage(result);
    if (message.isEmpty) return true;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    return false;
  }
}
