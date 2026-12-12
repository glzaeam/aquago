import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

double haversineMeters(LatLng from, LatLng to) {
  const earthRadiusMeters = 6371000.0;
  final lat1 = from.latitude * math.pi / 180;
  final lat2 = to.latitude * math.pi / 180;
  final deltaLat = (to.latitude - from.latitude) * math.pi / 180;
  final deltaLng = (to.longitude - from.longitude) * math.pi / 180;
  final a = math.pow(math.sin(deltaLat / 2), 2) +
      math.cos(lat1) * math.cos(lat2) * math.pow(math.sin(deltaLng / 2), 2);
  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return earthRadiusMeters * c;
}

String formatDistance(double meters) {
  if (meters < 1000) {
    final rounded = meters < 10 ? meters.round() : meters.round();
    return '$rounded m';
  }
  final km = meters / 1000;
  return '${km.toStringAsFixed(km >= 10 ? 0 : 1)} km';
}

({LatLng southwest, LatLng northeast}) boundsOf(List<LatLng> points) {
  if (points.isEmpty) {
    throw ArgumentError('points cannot be empty');
  }
  var west = points.first.longitude;
  var east = points.first.longitude;
  var south = points.first.latitude;
  var north = points.first.latitude;
  for (final point in points.skip(1)) {
    west = math.min(west, point.longitude);
    east = math.max(east, point.longitude);
    south = math.min(south, point.latitude);
    north = math.max(north, point.latitude);
  }
  return (
    southwest: LatLng(south, west),
    northeast: LatLng(north, east),
  );
}

List<List<T>> nearbyGroups<T>(
  List<T> items,
  double radiusMeters,
  LatLng Function(T item) pointOf,
) {
  final groups = <List<T>>[];
  final used = List<bool>.filled(items.length, false);
  for (var i = 0; i < items.length; i++) {
    if (used[i]) continue;
    used[i] = true;
    final group = <T>[items[i]];
    for (var j = i + 1; j < items.length; j++) {
      if (used[j]) continue;
      if (haversineMeters(pointOf(items[i]), pointOf(items[j])) <= radiusMeters) {
        used[j] = true;
        group.add(items[j]);
      }
    }
    groups.add(group);
  }
  return groups;
}

bool isLiveLocationFresh({
  required DateTime? updatedAt,
  required DateTime now,
  required Duration staleThreshold,
}) {
  if (updatedAt == null) return false;
  final age = now.difference(updatedAt);
  return age >= Duration.zero && age <= staleThreshold;
}

bool shouldWriteLiveLocation({
  required LatLng? previousPoint,
  required LatLng nextPoint,
  required DateTime? previousWriteAt,
  required DateTime now,
  required Duration minimumInterval,
  required double minimumDistanceMeters,
}) {
  if (previousWriteAt == null) return true;
  if (now.difference(previousWriteAt) < minimumInterval) return false;
  if (previousPoint == null) return true;
  return haversineMeters(previousPoint, nextPoint) >= minimumDistanceMeters;
}
