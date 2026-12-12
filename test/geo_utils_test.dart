import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:aquago/models/geo_utils.dart';

void main() {
  test('haversine calculates a known Davao-area distance', () {
    final distance = haversineMeters(
      const LatLng(7.0731, 125.6128),
      const LatLng(7.0731, 125.6228),
    );
    expect(distance, closeTo(1087, 20));
  });

  test('formats distances', () {
    expect(formatDistance(450), '450 m');
    expect(formatDistance(2300), '2.3 km');
  });

  test('bounds and nearby groups', () {
    final points = [
      const LatLng(7.1, 125.6),
      const LatLng(7.2, 125.7),
      const LatLng(7.21, 125.71),
    ];
    final bounds = boundsOf(points);
    expect(bounds.southwest.latitude, 7.1);
    expect(bounds.northeast.longitude, 125.71);
    final groups = nearbyGroups(
      points,
      3000,
      (point) => point,
    );
    expect(groups.length, 2);
  });

  test('freshness and throttling rules', () {
    final now = DateTime(2026, 6, 1, 12);
    expect(
      isLiveLocationFresh(
        updatedAt: now.subtract(const Duration(minutes: 4)),
        now: now,
        staleThreshold: const Duration(minutes: 5),
      ),
      isTrue,
    );
    expect(
      isLiveLocationFresh(
        updatedAt: now.subtract(const Duration(minutes: 6)),
        now: now,
        staleThreshold: const Duration(minutes: 5),
      ),
      isFalse,
    );
    expect(
      shouldWriteLiveLocation(
        previousPoint: const LatLng(7.0731, 125.6128),
        nextPoint: const LatLng(7.0732, 125.6128),
        previousWriteAt: now.subtract(const Duration(seconds: 10)),
        now: now,
        minimumInterval: const Duration(seconds: 15),
        minimumDistanceMeters: 25,
      ),
      isFalse,
    );
    expect(
      shouldWriteLiveLocation(
        previousPoint: const LatLng(7.0731, 125.6128),
        nextPoint: const LatLng(7.0735, 125.6128),
        previousWriteAt: now.subtract(const Duration(seconds: 16)),
        now: now,
        minimumInterval: const Duration(seconds: 15),
        minimumDistanceMeters: 25,
      ),
      isTrue,
    );
  });
}
