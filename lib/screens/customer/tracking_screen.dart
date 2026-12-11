import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../widgets/app_card.dart';
import '../../widgets/info_row.dart';
import '../../widgets/initials_avatar.dart';
import '../../widgets/order_actions.dart';
import '../../widgets/order_timeline.dart';
import '../../widgets/proof_photo.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/store_stream_state.dart';

class TrackingScreen extends StatelessWidget {
  const TrackingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final order = store.currentOrder;
        return StoreStreamState(
          ready: store.ordersReady,
          error: store.ordersError,
          onRetry: store.retryOrders,
          errorLabel: 'Could not load your orders.',
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const PageTitle('Track order'),
              if (order == null)
                AppCard(
                  child: Text(
                    'You have no orders yet. Place one from Home.',
                    style: context.tBody,
                  ),
                )
              else ...[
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
                          LucideIcons.package,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              order.id,
                              style: context.tTitle.copyWith(fontSize: 16),
                            ),
                            Text(
                              '${order.itemLabel} · ${order.payment.shortLabel}',
                              style: context.tBody.copyWith(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          StatusChip.forOrder(order.status),
                          const SizedBox(height: 6),
                          Text(
                            peso(order.total),
                            style: context.tTitle.copyWith(
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SectionHeader('Delivery progress'),
                AppCard(child: OrderTimeline(order: order)),
                if (order.rider != null && order.isActive) ...[
                  const SectionHeader('Your rider'),
                  AppCard(
                    child: Row(
                      children: [
                        InitialsAvatar(order.rider!),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(order.rider!, style: context.tTitle),
                              Text(
                                order.status == OrderStatus.outForDelivery
                                    ? 'Arriving in about 15 minutes'
                                    : 'Assigned to your order',
                                style: context.tBody.copyWith(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        IconButton.filled(
                          onPressed: () =>
                              showToast(context, 'Calling ${order.rider}…'),
                          icon: const Icon(LucideIcons.phone),
                        ),
                      ],
                    ),
                  ),
                ],
                const SectionHeader('Delivery address'),
                AppCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          LucideIcons.mapPin,
                          size: 20,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          order.address,
                          style: context.tTitle.copyWith(fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),
                if (order.proof != null) ...[
                  const SectionHeader('Delivery photo'),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: ProofPhoto(
                            proof: order.proof,
                            orderId: order.id,
                            stamp:
                                '${dayTimeLabel(order.proof!.deliveredAt)} · ${order.address}',
                          ),
                        ),
                        const SizedBox(height: 12),
                        InfoRow('Received by', order.proof!.receivedBy),
                        if (order.rider != null)
                          InfoRow('Delivered by', order.rider!),
                      ],
                    ),
                  ),
                ],
                CustomerCancelOrderButton(order: order),
              ],
            ],
          ),
        );
      },
    );
  }
}