import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../widgets/app_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/store_stream_state.dart';
import '../shared/order_detail_screen.dart';

class DeliveryHistoryScreen extends StatelessWidget {
  const DeliveryHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final orders = store.riderHistory;
        return StoreStreamState(
          ready: store.ordersReady,
          error: store.ordersError,
          onRetry: store.retryOrders,
          errorLabel: 'Could not load delivery history.',
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const PageTitle('Delivery history'),
              if (orders.isEmpty)
                AppCard(
                  child: Text(
                    'No completed deliveries yet.',
                    style: context.tBody,
                  ),
                ),
              for (final order in orders) _HistoryCard(order: order),
            ],
          ),
        );
      },
    );
  }
}

/// Same layout as the owner order card, with a View proof button inside.
class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final payment = order.payment == PaymentMethod.gcash ? 'GCash' : 'Cash';
    final when = dayTimeLabel(order.proof?.deliveredAt ?? order.createdAt);

    return AppCard(
      onTap: () => openOrderDetail(context, order),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  order.customerName,
                  style: context.tTitle.copyWith(fontSize: 15),
                ),
              ),
              StatusChip.forOrder(order.status),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${order.id} · ${order.itemLabel} · $payment',
            style: context.tBody.copyWith(
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 8),
          _Line(LucideIcons.mapPin, order.address),
          const Divider(height: 24),
          Row(
            children: [
              const Icon(
                LucideIcons.clock,
                size: 15,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(when, style: context.tBody.copyWith(fontSize: 12)),
              ),
              Text(
                peso(order.total),
                style: context.tTitle.copyWith(
                  fontSize: 18,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => openOrderDetail(context, order),
              icon: const Icon(LucideIcons.camera, size: 16),
              label: const Text('View proof'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                minimumSize: const Size(0, 40),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: AppColors.textSecondary),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: context.tBody)),
      ],
    );
  }
}