import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/dispatch_planner.dart';
import '../../models/order.dart';
import '../../models/rider_vehicle.dart';
import '../../models/user_profile.dart';
import '../../services/staff_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/initials_avatar.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/store_stream_state.dart';
import '../../widgets/order_actions.dart';
import 'order_management_screen.dart';
import 'staff_management_screen.dart';
import 'live_map_screen.dart';
import 'package:latlong2/latlong.dart';
import '../../models/geo_utils.dart';
import '../../services/station_settings_service.dart';

class DispatchBoardScreen extends StatefulWidget {
  const DispatchBoardScreen({super.key});

  @override
  State<DispatchBoardScreen> createState() => _DispatchBoardScreenState();
}

class _DispatchBoardScreenState extends State<DispatchBoardScreen> {
  int _riderStreamKey = 0;

  void _retryRiders() => setState(() => _riderStreamKey++);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dispatch board'),
        actions: [
          IconButton(
            tooltip: 'Live map',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const LiveMapScreen(),
              ),
            ),
            icon: const Icon(LucideIcons.map),
          ),
        ],
      ),
      body: StreamBuilder<List<UserProfile>>(
        key: ValueKey(_riderStreamKey),
        stream: StaffService.instance.riders(),
        builder: (context, riderSnapshot) {
          if (riderSnapshot.hasError) {
            return _LoadError(
              message: 'Could not load rider accounts.',
              onRetry: _retryRiders,
            );
          }
          if (!riderSnapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          return ListenableBuilder(
            listenable: AppStore.instance,
            builder: (context, _) {
              final store = AppStore.instance;
              final orders = store.orders;
              final activeRiders = riderSnapshot.data!
                  .where((rider) => rider.active)
                  .toList(growable: false);
              final loads = activeRiders
                  .map((rider) => computeLoad(rider, orders))
                  .toList(growable: false);
              final waiting = sortByUrgency(
                orders.where(_isWaiting).toList(growable: false),
              );
              final demand = demandVsCapacity(
                waiting,
                loads.where((load) => load.onDuty).toList(growable: false),
              );
              final pendingCount = orders
                  .where((order) => order.status == OrderStatus.pending)
                  .length;
              final nearby = nearbyGroups<Order>(
                waiting
                    .where((order) => order.hasDeliveryPin)
                    .toList(growable: false),
                1000,
                (order) =>
                    LatLng(order.deliveryLat!, order.deliveryLng!),
              ).where((group) => group.length > 1).toList(growable: false);

              return StoreStreamState(
                ready: store.ordersReady,
                error: store.ordersError,
                onRetry: store.retryOrders,
                errorLabel: 'Could not load dispatch orders.',
                child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  _DemandBanner(
                    demand: demand,
                    onStaffTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const StaffManagementScreen(),
                      ),
                    ),
                  ),
                  const SectionHeader('Riders'),
                  if (activeRiders.isEmpty)
                    AppCard(
                      child: Text(
                        'No active riders available.',
                        style: context.tBody,
                      ),
                    ),
                  for (final rider in activeRiders)
                    _RiderLoadCard(
                      rider: rider,
                      load: loads.firstWhere(
                        (load) => load.riderId == rider.uid,
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              StaffManagementScreen(initialRiderUid: rider.uid),
                        ),
                      ),
                    ),
                  const SectionHeader('Waiting orders'),
                  if (nearby.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final group in nearby)
                          ActionChip(
                            label: Text(
                              'Nearby: ${group.map((order) => order.id).join(', ')}',
                            ),
                            onPressed: () {},
                          ),
                      ],
                    ),
                  if (waiting.isEmpty)
                    AppCard(
                      child: Text('Nothing waiting.', style: context.tBody),
                    ),
                  for (final order in waiting)
                    Builder(
                      builder: (context) {
                        final suggestions = rankRiders(loads, order);
                        return _WaitingOrderCard(
                          order: order,
                          suggestion: suggestions.isEmpty
                              ? null
                              : suggestions.first,
                          onChooseRider: () =>
                              showRankedRiderPicker(context, order),
                          onAssignSuggested: (suggestion) async {
                            final assigned = await assignRiderWithConfirmation(
                              context: context,
                              order: order,
                              suggestion: suggestion,
                            );
                            if (assigned && context.mounted) {
                              showToast(
                                context,
                                'Assigned to ${suggestion.load.riderName}.',
                              );
                            }
                          },
                        );
                      },
                    ),
                  const SectionHeader('Pending approval'),
                  AppCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '$pendingCount orders need approval',
                            style: context.tBody,
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => OrderManagementScreen(
                                initialFilter: 1,
                                onOpenDispatch: () =>
                                    Navigator.of(context).pop(),
                              ),
                            ),
                          ),
                          child: const Text('Review'),
                        ),
                      ],
                    ),
                  ),
                ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

bool _isWaiting(Order order) =>
    order.riderId == null &&
    (order.status == OrderStatus.accepted ||
        order.status == OrderStatus.preparing);

class _DemandBanner extends StatelessWidget {
  const _DemandBanner({required this.demand, required this.onStaffTap});

  final DemandSummary demand;
  final VoidCallback onStaffTap;

  @override
  Widget build(BuildContext context) {
    final short = demand.shortBy > 0;
    return AppCard(
      color: Color.lerp(
        AppColors.surface,
        short ? AppColors.warning : AppColors.success,
        0.12,
      )!,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatusChip(
            short ? 'Capacity short' : 'Capacity covered',
            tone: short ? Tone.warning : Tone.success,
          ),
          const SizedBox(height: 8),
          Text(
            '${demand.unassignedGallons} containers waiting · '
            '${demand.availableCapacity} containers of space · '
            '${short ? 'short by ${demand.shortBy}' : 'capacity covered'}',
            style: context.tTitle,
          ),
          if (short) ...[
            const SizedBox(height: 4),
            Text('Add a rider, or plan a second trip.', style: context.tBody),
          ],
          if (demand.ridersWithoutCapacity > 0) ...[
            const SizedBox(height: 4),
            TextButton(
              onPressed: onStaffTap,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                alignment: Alignment.centerLeft,
              ),
              child: Text(
                '${demand.ridersWithoutCapacity} riders have no capacity set · '
                'Staff management',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RiderLoadCard extends StatelessWidget {
  const _RiderLoadCard({
    required this.rider,
    required this.load,
    required this.onTap,
  });

  final UserProfile rider;
  final RiderLoad load;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final vehicle = rider.riderVehicle;
    final progress = load.capacity == null
        ? 0.0
        : (load.nextTrip / load.capacity!).clamp(0.0, 1.0).toDouble();

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InitialsAvatar(rider.displayName, size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(rider.displayName, style: context.tTitle),
                    Row(
                      children: [
                        Icon(
                          _vehicleIcon(rider.vehicleType),
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${vehicle.type?.label ?? 'Vehicle type not set'}'
                            '${vehicle.label == null || vehicle.label!.isEmpty ? '' : ' · ${vehicle.label}'}',
                            style: context.tBody,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              StatusChip(
                load.onDuty ? 'On duty' : 'Off duty',
                tone: load.onDuty ? Tone.success : Tone.neutral,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (load.capacity == null)
            const StatusChip('Capacity not set', tone: Tone.warning),
          LinearProgressIndicator(value: progress),
          const SizedBox(height: 4),
          Text(
            load.capacity == null
                ? 'Next trip: ${load.nextTrip} · Capacity not set'
                : 'Next trip: ${load.nextTrip} of ${load.capacity} containers',
            style: context.tBody,
          ),
          Text('On the road: ${load.onTheRoad}', style: context.tBody),
        ],
      ),
    );
  }
}

class _WaitingOrderCard extends StatelessWidget {
  const _WaitingOrderCard({
    required this.order,
    required this.suggestion,
    required this.onChooseRider,
    required this.onAssignSuggested,
  });

  final Order order;
  final RiderSuggestion? suggestion;
  final VoidCallback onChooseRider;
  final ValueChanged<RiderSuggestion> onAssignSuggested;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(order.customerName, style: context.tTitle)),
              StatusChip.forOrder(order.status),
            ],
          ),
          const SizedBox(height: 4),
          Text('${order.quantity} containers', style: context.tBody),
          Text(order.address, style: context.tBody),
          if (order.hasDeliveryPin &&
              StationSettingsService.instance.settings.latitude != null &&
              StationSettingsService.instance.settings.longitude != null)
            Text(
              '${formatDistance(haversineMeters(
                LatLng(
                  StationSettingsService.instance.settings.latitude!,
                  StationSettingsService.instance.settings.longitude!,
                ),
                LatLng(order.deliveryLat!, order.deliveryLng!),
              ))} from the station',
              style: context.tBody,
            ),
          Text(
            order.schedule.isEmpty
                ? (order.scheduledStart ?? order.createdAt).toLocal().toString()
                : order.schedule,
            style: context.tBody,
          ),
          const SizedBox(height: 4),
          Text(
            suggestion == null
                ? 'Suggested: No active riders'
                : 'Suggested: ${suggestion!.load.riderName} '
                      '(${suggestion!.reason})',
            style: context.tBody,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: suggestion == null
                      ? null
                      : () => onAssignSuggested(suggestion!),
                  child: const Text('Assign suggested'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: onChooseRider,
                  child: const Text('Choose rider'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message),
        TextButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    ),
  );
}

IconData _vehicleIcon(String? type) => switch (type) {
  'motorcycle' => LucideIcons.motorbike,
  'tricycle' => LucideIcons.busFront,
  'bicycle' => LucideIcons.bike,
  'van' => LucideIcons.truck,
  _ => LucideIcons.carFront,
};
