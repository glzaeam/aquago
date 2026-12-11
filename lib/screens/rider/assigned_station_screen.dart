import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../services/station_settings_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/section_header.dart';

class AssignedStationScreen extends StatelessWidget {
  const AssignedStationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Assigned station')),
      body: AnimatedBuilder(
        animation: StationSettingsService.instance,
        builder: (context, _) {
          final service = StationSettingsService.instance;
          if (service.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (service.error != null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Could not load the station', style: context.tBody),
                  TextButton(
                    onPressed: service.start,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }
          final station = service.settings;
          final now = DateTime.now();
          final open = station.isOpenAt(now);
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              AppCard(
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        LucideIcons.store,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(station.name, style: context.tHeading),
                          const SizedBox(height: 6),
                          _OpenPill(open: open),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SectionHeader('Details'),
              AppCard(
                child: Column(
                  children: [
                    _DetailRow(
                      icon: LucideIcons.mapPin,
                      label: 'Address',
                      value: station.address,
                    ),
                    const Divider(height: 24),
                    _DetailRow(
                      icon: LucideIcons.phone,
                      label: 'Phone',
                      value: station.phone,
                      trailing: IconButton(
                        tooltip: 'Copy phone',
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: station.phone));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Phone copied')),
                          );
                        },
                        icon: const Icon(
                          LucideIcons.copy,
                          size: 20,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const Divider(height: 24),
                    _DetailRow(
                      icon: LucideIcons.clock,
                      label: "Today's hours",
                      value: station.hoursLabel(now),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _OpenPill extends StatelessWidget {
  const _OpenPill({required this.open});

  final bool open;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: open ? const Color(0xFFDCFCE7) : AppColors.background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        open ? 'Open now' : 'Closed',
        style: context.tBody.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: open ? AppColors.success : AppColors.textSecondary,
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: context.tBody.copyWith(fontSize: 12)),
              Text(value, style: context.tTitle),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}
