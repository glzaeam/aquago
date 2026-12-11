import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../models/order_lifecycle.dart';
import '../../widgets/app_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/info_row.dart';
import '../../widgets/initials_avatar.dart';
import '../../widgets/status_chip.dart';
import 'proof_of_delivery_screen.dart';

class DeliveryDetailsScreen extends StatefulWidget {
  const DeliveryDetailsScreen({super.key, required this.order});

  final Order order;

  @override
  State<DeliveryDetailsScreen> createState() => _DeliveryDetailsScreenState();
}

class _DeliveryDetailsScreenState extends State<DeliveryDetailsScreen> {
  bool _working = false;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final order = widget.order;

    return Scaffold(
      appBar: AppBar(title: const Text('Delivery details')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final user = store.currentUserProfile;
          final allowed = user == null
              ? const <OrderStatus>[]
              : OrderLifecycle.allowedNext(order: order, user: user);
          final canStartDelivery = allowed.contains(OrderStatus.outForDelivery);
          final canCompleteDelivery = allowed.contains(OrderStatus.delivered);

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              AppCard(
                child: Row(
                  children: [
                    InitialsAvatar(order.customerName),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(order.customerName, style: context.tTitle),
                          Text(order.phone, style: context.tBody),
                        ],
                      ),
                    ),
                    StatusChip.forOrder(order.status),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: () =>
                          showToast(context, 'Calling ${order.customerName}…'),
                      icon: const Icon(LucideIcons.phone),
                    ),
                  ],
                ),
              ),
              AppCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        LucideIcons.mapPin,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Delivery address', style: context.tTitle),
                          Text(order.address, style: context.tBody),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Order ${order.id}', style: context.tTitle),
                    const SizedBox(height: 6),
                    InfoRow(order.itemLabel, peso(order.subtotal)),
                    InfoRow(
                      'Delivery fee',
                      order.deliveryFee == 0 ? 'Free' : peso(order.deliveryFee),
                    ),
                    const Divider(height: 20),
                    InfoRow(
                      order.payment == PaymentMethod.gcash
                          ? 'Paid by GCash'
                          : 'Collect cash',
                      peso(order.total),
                      bold: true,
                    ),
                  ],
                ),
              ),
              if (order.notes.isNotEmpty)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Instructions', style: context.tTitle),
                      Text(order.notes, style: context.tBody),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              if (canStartDelivery)
                CustomButton(
                  label: 'Mark as out for delivery',
                  isOutlined: true,
                  icon: LucideIcons.motorbike,
                  isLoading: _working,
                  onPressed: () => _startDelivery(store, order),
                ),
              if (canCompleteDelivery) ...[
                const SizedBox(height: 12),
                CustomButton(
                  label: 'Mark as delivered',
                  icon: LucideIcons.circleCheck,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ProofOfDeliveryScreen(order: order),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'You will add a photo as proof on the next screen.',
                  textAlign: TextAlign.center,
                  style: context.tBody.copyWith(fontSize: 12),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _startDelivery(AppStore store, Order order) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await store.setStatus(order, OrderStatus.outForDelivery);
      if (mounted) {
        showToast(context, 'Customer notified: your order is on the way.');
      }
    } on LifecycleException catch (error) {
      if (mounted) showToast(context, error.message);
    } catch (error) {
      if (mounted) showToast(context, error.toString());
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }
}