import 'package:material_ui/material_ui.dart';

import '../models/order.dart';

enum Tone { success, warning, info, danger, neutral }

extension OrderStatusTone on OrderStatus {
  Tone get tone => switch (this) {
    OrderStatus.pending => Tone.warning,
    OrderStatus.accepted => Tone.info,
    OrderStatus.preparing => Tone.info,
    OrderStatus.outForDelivery => Tone.info,
    OrderStatus.delivered => Tone.success,
    OrderStatus.cancelled => Tone.danger,
  };
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key, this.tone = Tone.neutral});

  StatusChip.forOrder(OrderStatus status, {Key? key})
    : this(status.label, key: key, tone: status.tone);

  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final (Color background, Color foreground) = switch (tone) {
      Tone.success => (const Color(0xFFDCFCE7), const Color(0xFF15803D)),
      Tone.warning => (const Color(0xFFFEF3C7), const Color(0xFFB45309)),
      Tone.info => (const Color(0xFFE8F5FC), const Color(0xFF08649B)),
      Tone.danger => (const Color(0xFFFEE2E2), const Color(0xFFB91C1C)),
      Tone.neutral => (const Color(0xFFF1F5F9), const Color(0xFF475569)),
    };
    // Sizes to its text, so long labels are not cut off.
    return Align(
      alignment: Alignment.centerLeft,
      widthFactor: 1,
      heightFactor: 1,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: foreground,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}