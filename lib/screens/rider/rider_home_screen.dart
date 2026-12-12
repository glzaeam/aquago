import 'package:firebase_auth/firebase_auth.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../services/user_settings_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/initials_avatar.dart';
import '../../widgets/quick_action.dart';
import '../../widgets/role_shell.dart';
import '../../widgets/section_header.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/store_stream_state.dart';
import 'assigned_station_screen.dart';
import 'delivery_details_screen.dart';
import 'rider_contact_screen.dart';

import 'package:firebase_auth/firebase_auth.dart';
import '../../services/live_tracking_service.dart';

class RiderHomeScreen extends StatelessWidget {
  const RiderHomeScreen({super.key});

  void _open(BuildContext context, Order order) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DeliveryDetailsScreen(order: order),
      ),
    );
  }

  Future<void> _toggleDuty(
    BuildContext context, {
    required bool onDuty,
    required bool hasActiveDelivery,
  }) async {
    if (onDuty && hasActiveDelivery) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cannot go off duty while you have active deliveries.'),
        ),
      );
      return;
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await UserSettingsService.instance.setOnDuty(uid, !onDuty);
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final assigned = [...store.riderOrders]
          ..sort(
            (a, b) => (a.status == OrderStatus.outForDelivery ? 0 : 1)
                .compareTo(b.status == OrderStatus.outForDelivery ? 0 : 1),
          );
        final pending = assigned
            .where((o) => o.status != OrderStatus.outForDelivery)
            .length;
        final next = assigned.isEmpty ? null : assigned.first;
        final later = assigned.skip(1).toList();
        final onDuty = store.currentUserProfile?.onDuty ?? false;
        final hasActiveDelivery = store.riderOrders.any(
          (order) =>
              order.status == OrderStatus.preparing ||
              order.status == OrderStatus.outForDelivery,
        );

        return StoreStreamState(
          ready: store.ordersReady,
          error: store.ordersError,
          onRetry: store.retryOrders,
          errorLabel: 'Could not load assigned deliveries.',
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const SizedBox(height: 16),
              _DutyCard(
                onDuty: onDuty,
                onChanged: (_) => _toggleDuty(
                  context,
                  onDuty: onDuty,
                  hasActiveDelivery: hasActiveDelivery,
              AnimatedBuilder(
                animation: LiveTrackingService.instance,
                builder: (context, _) {
                  final tracking = LiveTrackingService.instance;
                  return AppCard(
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
                            onPressed: () async {
                              await tracking.enable();
                            },
                            child: const Text('Enable'),
                          ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: ActionChip(
                  avatar: Icon(
                    onDuty ? LucideIcons.circleCheck : LucideIcons.circle,
                    size: 18,
                  ),
                  label: Text(onDuty ? 'On duty' : 'Off duty'),
                  onPressed: () async {
                    if (onDuty && hasActiveDelivery) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Cannot go off duty while you have active deliveries.',
                          ),
                        ),
                      );
                      return;
                    }
                    final uid = FirebaseAuth.instance.currentUser?.uid;
                    if (uid == null) return;
                    await UserSettingsService.instance.setOnDuty(uid, !onDuty);
                  },
                ),
              ),
              const SizedBox(height: 4),
              StatGrid(
                cards: [
                  StatCard(
                    icon: LucideIcons.package,
                    label: 'Assigned',
                    value: '${assigned.length}',
                  ),
                  StatCard(
                    icon: LucideIcons.circleCheck,
                    label: 'Completed today',
                    value: '${store.riderCompleted}',
                  ),
                  StatCard(
                    icon: LucideIcons.hourglass,
                    label: 'Pending',
                    value: '$pending',
                  ),
                  StatCard(
                    icon: LucideIcons.banknote,
                    label: 'Cash to collect',
                    value: peso(store.riderCashToCollect),
                  ),
                ],
              ),
              const SectionHeader('Quick actions'),
              Row(
                children: [
                  QuickAction(
                    icon: LucideIcons.truck,
                    label: 'Deliveries',
                    badgeCount: pending,
                    onTap: () => RoleShell.of(context)?.goTo(1),
                  ),
                  QuickAction(
                    icon: LucideIcons.history,
                    label: 'History',
                    onTap: () => RoleShell.of(context)?.goTo(2),
                  ),
                  QuickAction(
                    icon: LucideIcons.store,
                    label: 'Station',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AssignedStationScreen(),
                      ),
                    ),
                  ),
                  QuickAction(
                    icon: LucideIcons.phone,
                    label: 'Contact',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const RiderContactScreen(),
                      ),
                    ),
                  ),
                ],
              ),
              const SectionHeader('Next stop'),
              if (next == null)
                AppCard(
                  child: Text(
                    'No deliveries assigned right now.',
                    style: context.tBody,
                  ),
                )
              else
                _NextStopCard(order: next, onTap: () => _open(context, next)),
              if (later.isNotEmpty) ...[
                SectionHeader(
                  'Later today',
                  action: 'See all',
                  onAction: () => RoleShell.of(context)?.goTo(1),
                ),
                for (final order in later)
                  AppCard(
                    onTap: () => _open(context, order),
                    child: Row(
                      children: [
                        InitialsAvatar(order.customerName),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(order.customerName, style: context.tTitle),
                              Text(
                                '${order.address} · ${order.quantity} gallons',
                                style: context.tBody.copyWith(fontSize: 12),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          order.schedule.split(', ').last,
                          style: context.tBody.copyWith(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _DutyCard extends StatelessWidget {
  const _DutyCard({required this.onDuty, required this.onChanged});

  final bool onDuty;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: onDuty ? const Color(0xFFDCFCE7) : AppColors.primaryLight,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              onDuty ? LucideIcons.circleCheck : LucideIcons.circle,
              color: onDuty ? AppColors.success : AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(onDuty ? 'On duty' : 'Off duty', style: context.tTitle),
                Text(
                  onDuty
                      ? 'You can receive new deliveries.'
                      : 'Go on duty to receive deliveries.',
                  style: context.tBody.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          Switch(value: onDuty, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _NextStopCard extends StatelessWidget {
  const _NextStopCard({required this.order, required this.onTap});

  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            const Positioned(
              right: -14,
              top: -14,
              child: Icon(
                LucideIcons.droplet,
                size: 120,
                color: Color(0x1FFFFFFF),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x26FFFFFF),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          order.status.label,
                          style: context.tBody.copyWith(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        order.id,
                        style: context.tBody.copyWith(
                          color: AppColors.onPrimarySoft,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    order.customerName,
                    style: context.tTitle.copyWith(
                      color: Colors.white,
                      fontSize: 22,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0x1FFFFFFF),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        _HeroLine(LucideIcons.mapPin, order.address),
                        const SizedBox(height: 8),
                        _HeroLine(
                          LucideIcons.package,
                          '${order.quantity} gallons · ${order.payment.shortLabel}',
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Divider(height: 1, color: Color(0x33FFFFFF)),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Total',
                                style: context.tBody.copyWith(
                                  color: AppColors.onPrimarySoft,
                                ),
                              ),
                            ),
                            Text(
                              peso(order.total),
                              style: context.tTitle.copyWith(
                                color: Colors.white,
                                fontSize: 22,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'View details',
                            style: context.tTitle.copyWith(
                              color: AppColors.primaryDark,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(
                            LucideIcons.arrowRight,
                            size: 16,
                            color: AppColors.primaryDark,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroLine extends StatelessWidget {
  const _HeroLine(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.onPrimarySoft),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: context.tBody.copyWith(color: Colors.white),
          ),
        ),
      ],
    );
  }
}