import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../widgets/app_card.dart';
import '../../widgets/bar_chart.dart';
import '../../widgets/order_card.dart';
import '../../widgets/role_shell.dart';
import '../../widgets/section_header.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/store_stream_state.dart';
import '../shared/order_detail_screen.dart';
import 'dispatch_board_screen.dart';
import 'delivery_management_screen.dart';
import 'gallon_tracking_screen.dart';
import 'live_map_screen.dart';

class OwnerDashboardScreen extends StatelessWidget {
  const OwnerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final recent = [...store.orders]
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        final waitingCount = store.orders
            .where(
              (order) =>
                  order.riderId == null &&
                  (order.status == OrderStatus.accepted ||
                      order.status == OrderStatus.preparing),
            )
            .length;
        final now = DateTime.now();
        const weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
        final labels = [
          for (var i = 6; i >= 0; i--)
            weekdays[now.subtract(Duration(days: i)).weekday - 1],
        ];
        final salesByDay = List<int>.generate(7, (index) {
          final day = DateTime(
            now.year,
            now.month,
            now.day,
          ).subtract(Duration(days: 6 - index));
          return store.orders
              .where((order) {
                final deliveredAt = order.proof?.deliveredAt ?? order.createdAt;
                return order.status == OrderStatus.delivered &&
                    deliveredAt.year == day.year &&
                    deliveredAt.month == day.month &&
                    deliveredAt.day == day.day;
              })
              .fold<int>(0, (total, order) => total + order.total);
        });

        return StoreStreamState(
          ready: store.ordersReady,
          error: store.ordersError,
          onRetry: store.retryOrders,
          errorLabel: 'Could not load dashboard orders.',
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const SizedBox(height: 16),
              StatGrid(
                cards: [
                  StatCard(
                    icon: LucideIcons.banknote,
                    label: 'Sales today',
                    value: peso(store.salesToday),
                    delta: '+12%',
                  ),
                  StatCard(
                    icon: LucideIcons.receiptText,
                    label: 'Orders today',
                    value: '${store.ordersToday}',
                  ),
                  StatCard(
                    icon: LucideIcons.hourglass,
                    label: 'Pending',
                    value: '${store.pendingCount}',
                  ),
                  StatCard(
                    icon: LucideIcons.circleCheck,
                    label: 'Delivered',
                    value: '${store.deliveredToday}',
                  ),
                ],
              ),
              const SectionHeader('Quick actions'),
              Row(
                children: [
                  _QuickAction(
                    icon: LucideIcons.receiptText,
                    label: 'Orders',
                    onTap: () => RoleShell.of(context)?.goTo(1),
                  ),
                  _QuickAction(
                    icon: LucideIcons.truck,
                    label: 'Deliveries',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const DeliveryManagementScreen(),
                      ),
                    ),
                  ),
                  _QuickAction(
                    icon: LucideIcons.droplet,
                    label: 'Gallons',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const GallonTrackingScreen(),
                      ),
                    ),
                  ),
                  _QuickAction(
                    icon: LucideIcons.usersRound,
                    label: 'Customers',
                    onTap: () => RoleShell.of(context)?.goTo(2),
                  ),
                  _QuickAction(
                    icon: LucideIcons.route,
                    label: 'Dispatch',
                    badgeCount: waitingCount,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const DispatchBoardScreen(),
                      ),
                    ),
                  ),
                  _QuickAction(
                    icon: LucideIcons.map,
                    label: 'Live map',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const LiveMapScreen(),
                      ),
                    ),
                  ),
                ],
              ),
              const SectionHeader('Sales overview', action: 'Last 7 days'),
              AppCard(
                child: SimpleBarChart(
                  values: salesByDay,
                  labels: labels,
                  highlightIndex: 6,
                ),
              ),
              SectionHeader(
                'Recent orders',
                action: 'See all',
                onAction: () => RoleShell.of(context)?.goTo(1),
              ),
              for (final order in recent.take(3))
                OrderCard(
                  order: order,
                  showActions: false,
                  onTap: () => openOrderDetail(context, order, ownerMode: true),
                ),
              if (recent.isEmpty)
                AppCard(child: Text('No orders yet.', style: context.tBody)),
            ],
          ),
        );
      },
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(icon, color: AppColors.primary, size: 26),
                  ),
                  if (badgeCount > 0)
                    Positioned(
                      top: -5,
                      right: -7,
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 20,
                          minHeight: 20,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: AppColors.error,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          badgeCount > 99 ? '99+' : '$badgeCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(label, style: context.tBody.copyWith(fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}
