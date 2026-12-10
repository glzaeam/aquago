import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/utils/navigation.dart';
import '../data/app_store.dart';
import '../models/dispatch_planner.dart';
import '../models/order.dart';
import '../models/order_lifecycle.dart';
import '../models/user_profile.dart';
import '../models/user_role.dart';
import '../services/staff_service.dart';
import 'status_chip.dart';

class OrderActions extends StatefulWidget {
  const OrderActions({super.key, required this.order});

  final Order order;

  @override
  State<OrderActions> createState() => _OrderActionsState();
}

class _OrderActionsState extends State<OrderActions> {
  Order get order => widget.order;
  bool _working = false;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final user = store.currentUserProfile;
    if (user == null || user.role != UserRole.owner) {
      return const SizedBox.shrink();
    }

    final allowed = OrderLifecycle.allowedNext(order: order, user: user);
    final actions = <Widget>[];
    if (allowed.contains(OrderStatus.cancelled)) {
      actions.add(
        _SmallButton(
          label: order.status == OrderStatus.pending
              ? 'Reject'
              : 'Cancel order',
          danger: true,
          enabled: !_working,
          onPressed: () => _setStatus(OrderStatus.cancelled),
        ),
      );
    }
    if (allowed.contains(OrderStatus.accepted)) {
      actions.add(
        _SmallButton(
          label: 'Accept',
          filled: true,
          enabled: !_working,
          onPressed: () => _setStatus(OrderStatus.accepted),
        ),
      );
    }
    if (allowed.contains(OrderStatus.preparing)) {
      actions.add(
        _SmallButton(
          label: 'Start preparing',
          filled: true,
          enabled: !_working,
          onPressed: () => _setStatus(OrderStatus.preparing),
        ),
      );
    }
    if (OrderLifecycle.canAssignRider(order, user)) {
      actions.add(
        _SmallButton(
          label: order.riderId == null ? 'Assign rider' : 'Change rider',
          icon: LucideIcons.userPlus,
          enabled: !_working,
          onPressed: _pickRider,
        ),
      );
    }

    if (actions.isNotEmpty) {
      return Align(
        alignment: Alignment.centerRight,
        child: Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: actions,
        ),
      );
    }
    if (order.status == OrderStatus.outForDelivery) {
      return Text('Rider: ${order.rider}. On the way.', style: context.tBody);
    }
    return const SizedBox.shrink();
  }

  Future<void> _setStatus(OrderStatus status) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await AppStore.instance.setStatus(order, status);
    } on LifecycleException catch (error) {
      if (mounted) showToast(context, error.message);
    } catch (error) {
      if (mounted) showToast(context, error.toString());
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _pickRider() {
    if (_working) return;
    showRankedRiderPicker(context, order);
  }
}

Future<void> showRankedRiderPicker(BuildContext context, Order order) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: StreamBuilder<List<UserProfile>>(
        stream: StaffService.instance.assignableRiders(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return SizedBox(
              height: 120,
              child: Center(
                child: Text('Could not load rider accounts: ${snapshot.error}'),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const SizedBox(
              height: 120,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return ListenableBuilder(
            listenable: AppStore.instance,
            builder: (context, _) {
              final orders = AppStore.instance.orders;
              final loads = snapshot.data!
                  .map((rider) => computeLoad(rider, orders))
                  .toList(growable: false);
              final suggestions = rankRiders(loads, order);
              if (suggestions.isEmpty) {
                return const SizedBox(
                  height: 120,
                  child: Center(child: Text('No active rider accounts found.')),
                );
              }
              return ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.78,
                ),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    12,
                    0,
                    12,
                    12,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        8,
                        0,
                        8,
                        8,
                      ),
                      child: Text('Assign a rider', style: sheetContext.tBig),
                    ),
                    for (final suggestion in suggestions)
                      _RiderSuggestionTile(
                        suggestion: suggestion,
                        onTap: () async {
                          final assigned = await assignRiderWithConfirmation(
                            context: sheetContext,
                            order: order,
                            suggestion: suggestion,
                          );
                          if (assigned && sheetContext.mounted) {
                            Navigator.of(sheetContext).pop();
                          }
                        },
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    ),
  );
}

Future<bool> assignRiderWithConfirmation({
  required BuildContext context,
  required Order order,
  required RiderSuggestion suggestion,
}) async {
  final load = suggestion.load;
  final warnings = <String>[];
  if (suggestion.fit == AssignFit.overCapacity ||
      suggestion.fit == AssignFit.orderBiggerThanVehicle) {
    warnings.add(
      'This would make ${load.nextTrip + order.quantity} of ${load.capacity} containers on the next trip. Assign anyway?',
    );
  }
  if (!load.onDuty) {
    warnings.add('This rider is off duty. Assign anyway?');
  }
  if (warnings.isNotEmpty) {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm rider assignment'),
        content: Text(warnings.join('\n\n')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Assign'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return false;
  }

  try {
    await AppStore.instance.assignRider(order, load.riderId);
    return context.mounted;
  } on LifecycleException catch (error) {
    if (context.mounted) showToast(context, error.message);
  } catch (error) {
    if (context.mounted) {
      showToast(context, 'Could not assign rider: $error');
    }
  }
  return false;
}

class _RiderSuggestionTile extends StatelessWidget {
  const _RiderSuggestionTile({required this.suggestion, required this.onTap});

  final RiderSuggestion suggestion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final load = suggestion.load;
    final capacity = load.capacity;
    final fitTone = switch (suggestion.fit) {
      AssignFit.fits => Tone.success,
      AssignFit.overCapacity ||
      AssignFit.orderBiggerThanVehicle => Tone.warning,
      AssignFit.capacityNotSet => Tone.neutral,
    };
    final fitLabel = switch (suggestion.fit) {
      AssignFit.fits => 'Fits',
      AssignFit.overCapacity => 'Over capacity',
      AssignFit.capacityNotSet => 'Capacity not set',
      AssignFit.orderBiggerThanVehicle => 'Order too large',
    };
    final vehicleLabel = switch (load.vehicleType) {
      'motorcycle' => 'Motorcycle',
      'tricycle' => 'Tricycle',
      'bicycle' => 'Bicycle',
      'van' => 'Van',
      'other' => 'Other',
      _ => 'Vehicle not set',
    };
    final progress = capacity == null
        ? 0.0
        : (load.nextTrip / capacity).clamp(0.0, 1.0).toDouble();

    return Card(
      color: AppColors.surface,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    _vehicleIcon(load.vehicleType),
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(load.riderName, style: context.tTitle),
                        Text(vehicleLabel, style: context.tBody),
                      ],
                    ),
                  ),
                  if (suggestion.isSuggested)
                    const StatusChip('Suggested', tone: Tone.info),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  StatusChip(
                    load.onDuty ? 'On duty' : 'Off duty',
                    tone: load.onDuty ? Tone.success : Tone.neutral,
                  ),
                  StatusChip(fitLabel, tone: fitTone),
                ],
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: progress),
              const SizedBox(height: 4),
              Text(
                capacity == null
                    ? '${load.nextTrip} containers on next trip · Capacity not set'
                    : '${load.nextTrip} of $capacity containers loaded',
                style: context.tBody,
              ),
              Text('On the road: ${load.onTheRoad}', style: context.tBody),
              Text(suggestion.reason, style: context.tBody),
            ],
          ),
        ),
      ),
    );
  }
}

IconData _vehicleIcon(String? type) => switch (type) {
  'motorcycle' => LucideIcons.motorbike,
  'tricycle' => LucideIcons.busFront,
  'bicycle' => LucideIcons.bike,
  'van' => LucideIcons.truck,
  _ => LucideIcons.carFront,
};

class CustomerCancelOrderButton extends StatefulWidget {
  const CustomerCancelOrderButton({super.key, required this.order});

  final Order order;

  @override
  State<CustomerCancelOrderButton> createState() =>
      _CustomerCancelOrderButtonState();
}

class _CustomerCancelOrderButtonState extends State<CustomerCancelOrderButton> {
  bool _working = false;
  Order get order => widget.order;

  @override
  Widget build(BuildContext context) {
    final user = AppStore.instance.currentUserProfile;
    if (user == null ||
        !OrderLifecycle.allowedNext(
          order: order,
          user: user,
        ).contains(OrderStatus.cancelled)) {
      return const SizedBox.shrink();
    }

    return Align(
      alignment: Alignment.centerRight,
      child: OutlinedButton.icon(
        onPressed: _working ? null : _cancel,
        icon: _working
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(LucideIcons.circleX, size: 18),
        label: const Text('Cancel order'),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.error,
          side: const BorderSide(color: AppColors.error),
          minimumSize: const Size(0, 38),
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
      ),
    );
  }

  Future<void> _cancel() async {
    setState(() => _working = true);
    try {
      await AppStore.instance.cancelOrder(widget.order);
    } on LifecycleException catch (error) {
      if (mounted) showToast(context, error.message);
    } catch (error) {
      if (mounted) showToast(context, error.toString());
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({
    required this.label,
    required this.onPressed,
    this.filled = false,
    this.danger = false,
    this.icon,
    this.enabled = true,
  });

  final String label;
  final VoidCallback onPressed;
  final bool filled;
  final bool danger;
  final IconData? icon;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.error : AppColors.primary;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    );
    const size = Size(0, 38);
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 16), const SizedBox(width: 6)],
        Text(label),
      ],
    );

    return filled
        ? FilledButton(
            onPressed: enabled ? onPressed : null,
            style: FilledButton.styleFrom(
              backgroundColor: color,
              minimumSize: size,
              shape: shape,
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
              ),
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: child,
          )
        : OutlinedButton(
            onPressed: enabled ? onPressed : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: color,
              side: BorderSide(color: color),
              minimumSize: size,
              shape: shape,
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
              ),
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: child,
          );
  }
}
