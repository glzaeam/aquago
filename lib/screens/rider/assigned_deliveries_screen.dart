import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../widgets/app_card.dart';
import '../../widgets/initials_avatar.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/store_stream_state.dart';
import 'delivery_details_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/live_tracking_service.dart';

class AssignedDeliveriesScreen extends StatefulWidget {
  const AssignedDeliveriesScreen({super.key});

  @override
  State<AssignedDeliveriesScreen> createState() =>
      _AssignedDeliveriesScreenState();
}

class _AssignedDeliveriesScreenState extends State<AssignedDeliveriesScreen> {
  bool _startingTrip = false;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final orders = store.riderOrders;
        final preparing = orders
            .where((order) => order.status == OrderStatus.preparing)
            .toList(growable: false);
        return StoreStreamState(
          ready: store.ordersReady,
          error: store.ordersError,
          onRetry: store.retryOrders,
          errorLabel: 'Could not load assigned deliveries.',
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const PageTitle('Deliveries'),
              if (preparing.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _startingTrip
                          ? null
                          : () => _startTrip(context, preparing),
                      icon: const Icon(LucideIcons.truck),
                      label: Text('Start trip (${preparing.length} orders)'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            const PageTitle('Deliveries'),
            AnimatedBuilder(
              animation: LiveTrackingService.instance,
              builder: (context, _) {
                final tracking = LiveTrackingService.instance;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AppCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            tracking.sharingEnabled && tracking.sharingCount > 0
                                ? 'Sharing live location for ${tracking.sharingCount} deliveries'
                                : 'Location is off: customers cannot see where you are',
                            style: context.tBody,
                          ),
                        ),
                        if (!tracking.sharingEnabled)
                          TextButton(
                            onPressed: () => tracking.enable(),
                            child: const Text('Enable'),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
            if (preparing.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FilledButton.icon(
                  onPressed: _startingTrip
                      ? null
                      : () => _startTrip(context, preparing),
                  icon: const Icon(LucideIcons.truck),
                  label: Text('Start trip (${preparing.length} orders)'),
                ),
              if (orders.isEmpty)
                AppCard(
                  child: Text(
                    'No deliveries assigned right now.',
                    style: context.tBody,
                  ),
                ),
              for (final order in orders) _DeliveryCard(order: order),
            ],
          ),
        );
      },
    );
  }

  Future<void> _startTrip(BuildContext context, List<Order> orders) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Start trip?'),
        content: Text(
          'Mark all ${orders.length} preparing orders as out for delivery?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Start trip'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    setState(() => _startingTrip = true);
    try {
      final skipped = await AppStore.instance.startTrip(orders);
      if (!context.mounted) return;
      final started = orders.length - skipped.length;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Trip started'),
          content: Text(
            [
              '$started orders started.',
              if (skipped.isNotEmpty)
                'Skipped:\n${skipped.entries.map((entry) => '${entry.key}: ${entry.value}').join('\n')}',
            ].join('\n\n'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (context.mounted) showToast(context, error.toString());
    } finally {
      if (mounted) setState(() => _startingTrip = false);
    }
  }
}

class _DeliveryCard extends StatelessWidget {
  const _DeliveryCard({required this.order});

  final Order order;

  Future<void> _navigate(BuildContext context) async {
    Uri uri;
    if (order.hasDeliveryPin) {
      final lat = order.deliveryLat!;
      final lng = order.deliveryLng!;
      uri = Uri.parse(
        'geo:$lat,$lng?q=$lat,$lng(${Uri.encodeComponent(order.customerName)})',
      );
    } else {
      uri = Uri.parse('geo:0,0?q=${Uri.encodeComponent(order.address)}');
    }
    var launched =
        await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && order.hasDeliveryPin) {
      final lat = order.deliveryLat!;
      final lng = order.deliveryLng!;
      launched = await launchUrl(
        Uri.parse(
          'https://www.openstreetmap.org/?mlat=$lat&mlon=$lng#map=18/$lat/$lng',
        ),
        mode: LaunchMode.externalApplication,
      );
    }
    if (!launched && context.mounted) {
      showToast(context, 'Could not open a maps app.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InitialsAvatar(order.customerName),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(order.customerName, style: context.tTitle),
                    Text(
                      order.id,
                      style: context.tBody.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              StatusChip.forOrder(order.status),
            ],
          ),
          const SizedBox(height: 12),
          _Line(LucideIcons.phone, order.phone),
          _Line(LucideIcons.mapPin, order.address),
          if (order.notes.isNotEmpty) _Line(LucideIcons.stickyNote, order.notes),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${order.quantity} gallons · ${order.payment == PaymentMethod.gcash ? 'GCash, paid' : 'Cash on delivery'}',
                    style: context.tBody,
                  ),
                ),
                Text(
                  peso(order.total),
                  style: context.tTitle.copyWith(
                    fontSize: 15,
                    color: AppColors.primaryDark,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _navigate(context),
                  icon: const Icon(LucideIcons.navigation, size: 18),
                  label: const Text('Navigate'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => DeliveryDetailsScreen(order: order),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    minimumSize: const Size(0, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('View details'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: context.tBody)),
        ],
      ),
    );
  }
}