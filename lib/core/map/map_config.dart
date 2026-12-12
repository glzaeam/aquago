import 'package:latlong2/latlong.dart';

class MapConfig {
  MapConfig._();

  static const String tileUrlTemplate =
      'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String userAgentPackageName = 'ph.aquago.app';
  static const LatLng defaultCenter = LatLng(7.0731, 125.6128);
  static const double defaultZoom = 13;
  static const double minZoom = 5;
  static const double maxZoom = 19;
  static const Duration liveLocationUpdateInterval = Duration(seconds: 15);
  static const double liveLocationMinimumDistanceMeters = 25;
  static const Duration liveLocationStaleThreshold = Duration(minutes: 5);
  static const String attributionText = '© OpenStreetMap contributors';
}
