import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../models/geo_utils.dart';
import '../../core/map/map_config.dart';
import '../../services/order_repository.dart';
import '../../services/station_settings_service.dart';
import '../../widgets/map/aqua_map.dart';
import '../shared/order_detail_screen.dart';

class LiveMapScreen extends StatelessWidget {
  const LiveMapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Live map')),
      body: ListenableBuilder(
        listenable: AppStore.instance,
        builder: (context, _) {
          final active = AppStore.instance.activeOrders;
          final station = StationSettingsService.instance.settings;
          final stationPoint =
              station.latitude != null && station.longitude != null
                  ? LatLng(station.latitude!, station.longitude!)
                  : null;
          return StreamBuilder<List<Map<String, dynamic>>>(
            stream: OrderRepository.instance.watchLiveLocations(),
            builder: (context, snapshot) {
              final live = snapshot.data ?? const [];
              final liveByOrder = <String, Map<String, dynamic>>{
                for (final item in live)
                  item['orderId'] as String: item,
              };
              final points = <LatLng>[
                ?stationPoint,
                for (final order in active)
                  if (order.hasDeliveryPin)
                    LatLng(order.deliveryLat!, order.deliveryLng!),
              ];
              final markers = <AquaMapMarker>[
                if (stationPoint != null)
                  AquaMapMarker(
                    point: stationPoint,
                    icon: LucideIcons.building2,
                    color: AppColors.textSecondary,
                  ),
                for (final order in active)
                  if (order.hasDeliveryPin)
                    AquaMapMarker(
                      point: LatLng(order.deliveryLat!, order.deliveryLng!),
                      icon: LucideIcons.mapPin,
                      color: _statusColor(order.status),
                      onTap: () => _showOrder(context, order),
                    ),
              ];
              for (final order in active) {
                final liveData = liveByOrder[order.id];
                final location = liveData?['location'];
                final updatedAt = liveData?['updatedAt'];
                final fresh = isLiveLocationFresh(
                  updatedAt: updatedAt is DateTime ? updatedAt : null,
                  now: DateTime.now(),
                  staleThreshold: MapConfig.liveLocationStaleThreshold,
                );
                if (fresh && location is GeoPoint) {
                  final point =
                      LatLng(location.latitude, location.longitude);
                  points.add(point);
                  markers.add(
                    AquaMapMarker(
                      point: point,
                      icon: LucideIcons.motorbike,
                      color: AppColors.success,
                      onTap: () => _showOrder(context, order),
                    ),
                  );
                }
              }
              return AquaMap(
                fitPoints: points.isEmpty ? null : points,
                markers: markers,
              );
            },
          );
        },
      ),
    );
  }

  Color _statusColor(OrderStatus status) => switch (status) {
        OrderStatus.pending => AppColors.warning,
        OrderStatus.accepted => AppColors.primary,
        OrderStatus.preparing => AppColors.orange,
        OrderStatus.outForDelivery => AppColors.success,
        _ => AppColors.textSecondary,
      };

  void _showOrder(BuildContext context, Order order) {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(order.customerName, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text('${order.quantity} containers · ${order.status.label}'),
            Text(order.address),
            Text('Rider: ${order.rider ?? 'Unassigned'}'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () {
                Navigator.of(context).pop();
                openOrderDetail(context, order, ownerMode: true);
              },
              child: const Text('Open order'),
            ),
          ],
        ),
      ),
    );
  }
}
