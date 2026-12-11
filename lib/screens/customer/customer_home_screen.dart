import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../models/product.dart';
import '../../services/station_settings_service.dart';
import '../../services/user_settings_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/quick_action.dart';
import '../../widgets/role_shell.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/store_stream_state.dart';
import 'order_screen.dart';
import 'saved_addresses_screen.dart';

class CustomerHomeScreen extends StatelessWidget {
  const CustomerHomeScreen({super.key});

  double _progress(OrderStatus status) => switch (status) {
    OrderStatus.pending => 0.15,
    OrderStatus.accepted => 0.35,
    OrderStatus.preparing => 0.55,
    OrderStatus.outForDelivery => 0.8,
    _ => 1,
  };

  String _hint(OrderStatus status) => switch (status) {
    OrderStatus.pending => 'Waiting for the station to accept',
    OrderStatus.accepted => 'Accepted. The station is getting ready',
    OrderStatus.preparing => 'Your water is being prepared',
    OrderStatus.outForDelivery => 'Arriving in about 15 minutes',
    _ => '',
  };

  void _push(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([
        store,
        StationSettingsService.instance,
        UserSettingsService.instance,
      ]),
      builder: (context, _) {
        final profile = store.currentUserProfile;
        final station = StationSettingsService.instance.settings;
        final address = profile?.address.isNotEmpty == true
            ? profile!.address
            : 'No saved address';
        final open = station.isOpenAt(DateTime.now());
        final current = store.currentOrder;
        final recent = store.myOrders
            .where((o) => !o.isActive)
            .take(2)
            .toList();

        return StoreStreamState(
          ready: store.ordersReady,
          error: store.ordersError,
          onRetry: store.retryOrders,
          errorLabel: 'Could not load your orders.',
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const SizedBox(height: 12),
              // Station + address
              AppCard(
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            LucideIcons.store,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(station.name, style: context.tTitle),
                        ),
                        StatusChip(
                          open ? 'Open now' : 'Closed',
                          tone: open ? Tone.success : Tone.neutral,
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        const Icon(
                          LucideIcons.mapPin,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            address,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.tBody.copyWith(
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Offer banner
              Container(
                clipBehavior: Clip.antiAlias,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Stack(
                  children: [
                    const Positioned(
                      right: -10,
                      top: -10,
                      child: Icon(
                        LucideIcons.droplet,
                        size: 110,
                        color: Color(0x2EFFFFFF),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 210,
                          child: Text(
                            station.freeDeliveryMinGallons == 0
                                ? 'Standard delivery fee applies'
                                : 'Free delivery on ${station.freeDeliveryMinGallons} gallons or more',
                            style: context.tTitle.copyWith(
                              color: Colors.white,
                              fontSize: 17,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Valid until Sunday',
                          style: context.tBody.copyWith(
                            color: AppColors.onPrimarySoft,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton(
                            onPressed: () =>
                                _push(context, const OrderScreen()),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppColors.primaryDark,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Order now'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Quick actions
              const SectionHeader('Quick actions'),
              Row(
                children: [
                  QuickAction(
                    icon: LucideIcons.droplet,
                    label: 'Order',
                    onTap: () => _push(context, const OrderScreen()),
                  ),
                  QuickAction(
                    icon: LucideIcons.mapPin,
                    label: 'Track',
                    onTap: () => RoleShell.of(context)?.goTo(2),
                  ),
                  QuickAction(
                    icon: LucideIcons.receiptText,
                    label: 'Orders',
                    onTap: () => RoleShell.of(context)?.goTo(1),
                  ),
                  QuickAction(
                    icon: LucideIcons.house,
                    label: 'Addresses',
                    onTap: () => _push(context, const SavedAddressesScreen()),
                  ),
                ],
              ),
              // Active order
              if (current != null && current.isActive) ...[
                const SectionHeader('Active order'),
                AppCard(
                  color: const Color(0xFFF3FAFE),
                  borderColor: const Color(0xFFBFE3F5),
                  onTap: () => RoleShell.of(context)?.goTo(2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Order ${current.id}', style: context.tTitle),
                          StatusChip.forOrder(current.status),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: _progress(current.status),
                          minHeight: 6,
                          backgroundColor: const Color(0xFFD6EAF6),
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(_hint(current.status), style: context.tBody),
                    ],
                  ),
                ),
              ],
              // Quick order
              const SectionHeader('Quick order'),
              for (var i = 0; i < kProducts.length; i++)
                if (station.products[i].available)
                  AppCard(
                    margin: const EdgeInsets.only(bottom: 10),
                    onTap: () => _push(
                      context,
                      OrderScreen(
                        initialProduct: kProducts[i].copyWith(
                          price: station.products[i].price,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            kProducts[i].icon,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(kProducts[i].name, style: context.tTitle),
                              Text(
                                kProducts[i].description,
                                style: context.tBody.copyWith(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          peso(station.products[i].price),
                          style: context.tTitle.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          LucideIcons.circlePlus,
                          color: AppColors.primary,
                        ),
                      ],
                    ),
                  ),
              // Recent
              if (recent.isNotEmpty) ...[
                SectionHeader(
                  'Recent orders',
                  action: 'See all',
                  onAction: () => RoleShell.of(context)?.goTo(1),
                ),
                for (final order in recent)
                  AppCard(
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            LucideIcons.receiptText,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(order.itemLabel, style: context.tTitle),
                              Text(
                                '${dayLabel(order.createdAt)} · ${order.status.label}',
                                style: context.tBody.copyWith(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          peso(order.total),
                          style: context.tTitle.copyWith(
                            color: AppColors.primary,
                          ),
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
