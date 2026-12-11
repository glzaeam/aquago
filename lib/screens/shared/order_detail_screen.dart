import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../widgets/app_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/info_row.dart';
import '../../widgets/initials_avatar.dart';
import '../../widgets/order_actions.dart';
import '../../widgets/order_timeline.dart';
import '../../widgets/proof_photo.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_chip.dart';

/// Shared by all roles. The owner sees action buttons (ownerMode: true).
class OrderDetailScreen extends StatelessWidget {
  const OrderDetailScreen({
    super.key,
    required this.order,
    this.ownerMode = false,
  });

  final Order order;
  final bool ownerMode;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Order ${order.id}')),
      body: ListenableBuilder(
        listenable: AppStore.instance,
        builder: (context, _) {
          final proof = order.proof;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              // Customer
              AppCard(
                child: Row(
                  children: [
                    InitialsAvatar(order.customerName),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.customerName,
                            style: context.tTitle.copyWith(fontSize: 16),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(
                                LucideIcons.phone,
                                size: 13,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                order.phone,
                                style: context.tBody.copyWith(fontSize: 12),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    StatusChip.forOrder(order.status),
                  ],
                ),
              ),

              // Progress
              const SectionHeader('Progress'),
              AppCard(child: OrderTimeline(order: order)),

              // Summary
              const SectionHeader('Order summary'),
              AppCard(
                child: Column(
                  children: [
                    InfoRow(order.itemLabel, peso(order.subtotal)),
                    InfoRow(
                      'Delivery fee',
                      order.deliveryFee == 0 ? 'Free' : peso(order.deliveryFee),
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Total',
                            style: context.tTitle.copyWith(fontSize: 16),
                          ),
                        ),
                        Text(
                          peso(order.total),
                          style: context.tTitle.copyWith(
                            fontSize: 20,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    InfoRow('Payment', order.payment.label),
                    InfoRow('Schedule', order.schedule),
                    if (ownerMode)
                      InfoRow('Rider', order.rider ?? 'Unassigned'),
                  ],
                ),
              ),

              // Address
              const SectionHeader('Delivery address'),
              AppCard(
                child: Column(
                  children: [
                    _IconBlock(
                      icon: LucideIcons.mapPin,
                      title: 'Address',
                      text: order.address,
                    ),
                    if (order.notes.isNotEmpty) ...[
                      const Divider(height: 24),
                      _IconBlock(
                        icon: LucideIcons.stickyNote,
                        title: 'Instructions',
                        text: order.notes,
                      ),
                    ],
                  ],
                ),
              ),

              // Proof
              if (proof != null) ...[
                const SectionHeader('Proof of delivery'),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: ProofPhoto(
                          proof: proof,
                          orderId: order.id,
                          stamp:
                              '${dayTimeLabel(proof.deliveredAt)} · ${order.address}',
                        ),
                      ),
                      const SizedBox(height: 12),
                      InfoRow('Received by', proof.receivedBy),
                      InfoRow('Delivered by', order.rider ?? 'Station staff'),
                      InfoRow('Delivered at', dayTimeLabel(proof.deliveredAt)),
                      InfoRow(
                        'Payment collected',
                        order.payment == PaymentMethod.gcash
                            ? 'Paid by GCash'
                            : (proof.cashCollected
                                  ? peso(order.total)
                                  : 'Not recorded'),
                      ),
                      InfoRow(
                        'Empty gallons returned',
                        '${proof.gallonsReturned}',
                      ),
                      if (proof.note.isNotEmpty) InfoRow('Note', proof.note),
                    ],
                  ),
                ),
              ],

              if (!ownerMode) CustomerCancelOrderButton(order: order),
              if (ownerMode && order.isActive) OrderActions(order: order),
              if (ownerMode && order.status == OrderStatus.delivered)
                CustomButton(
                  label: 'Report an issue',
                  isOutlined: true,
                  icon: LucideIcons.flag,
                  onPressed: () => showToast(
                    context,
                    'Issue reporting arrives with the backend.',
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Icon tile with a title and text, same style as the rider screens.
class _IconBlock extends StatelessWidget {
  const _IconBlock({
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 20, color: AppColors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.tBody.copyWith(fontSize: 12)),
              const SizedBox(height: 2),
              Text(text, style: context.tTitle.copyWith(fontSize: 14)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Opens the order detail screen. Owners get the action buttons.
void openOrderDetail(
  BuildContext context,
  Order order, {
  bool ownerMode = false,
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => OrderDetailScreen(order: order, ownerMode: ownerMode),
    ),
  );
}