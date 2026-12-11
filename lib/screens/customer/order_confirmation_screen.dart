import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../models/order.dart';
import '../../widgets/app_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/info_row.dart';
import '../../widgets/role_shell.dart';

class OrderConfirmationScreen extends StatelessWidget {
  const OrderConfirmationScreen({super.key, required this.order});

  final Order order;

  void _backToShell(BuildContext context, int tab) {
    final shell = RoleShell.of(context);
    Navigator.of(context).popUntil((route) => route.isFirst);
    shell?.goTo(tab);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 40, 20, 24),
          children: [
            Center(
              child: Container(
                width: 88,
                height: 88,
                decoration: const BoxDecoration(
                  color: Color(0xFFDCFCE7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.circleCheck,
                  size: 56,
                  color: AppColors.success,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Order placed',
              textAlign: TextAlign.center,
              style: context.tHeading,
            ),
            const SizedBox(height: 4),
            Text(
              'Reference number',
              textAlign: TextAlign.center,
              style: context.tBody,
            ),
            Text(
              order.id,
              textAlign: TextAlign.center,
              style: context.tBig.copyWith(color: AppColors.primary),
            ),
            const SizedBox(height: 24),
            AppCard(
              child: Column(
                children: [
                  InfoRow(order.itemLabel, peso(order.subtotal)),
                  InfoRow(
                    'Delivery fee',
                    order.deliveryFee == 0 ? 'Free' : peso(order.deliveryFee),
                  ),
                  const Divider(height: 20),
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
                ],
              ),
            ),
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
                      LucideIcons.clock,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Estimated delivery', style: context.tTitle),
                        Text(order.schedule, style: context.tBody),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            CustomButton(
              label: 'Track order',
              icon: LucideIcons.mapPin,
              onPressed: () => _backToShell(context, 2),
            ),
            const SizedBox(height: 12),
            CustomButton(
              label: 'Back to home',
              isOutlined: true,
              onPressed: () => _backToShell(context, 0),
            ),
          ],
        ),
      ),
    );
  }
}