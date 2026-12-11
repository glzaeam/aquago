import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/user_settings_service.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../widgets/app_card.dart';
import '../../widgets/section_header.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});
  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  bool _initialized = false;
  NotificationPreferences _preferences = const NotificationPreferences();

  Future<void> _toggle(bool orderUpdates, bool promotions) async {
    final old = _preferences;
    final next = NotificationPreferences(
      orderUpdates: orderUpdates,
      promotions: promotions,
    );
    setState(() => _preferences = next);
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      await UserSettingsService.instance.updatePreferences(uid, next);
    } catch (_) {
      if (!mounted) return;
      setState(() => _preferences = old);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save notification settings')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: AnimatedBuilder(
        animation: UserSettingsService.instance,
        builder: (context, _) {
          final profile = UserSettingsService.instance.profile;
          if (profile == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!_initialized) {
            _preferences = NotificationPreferences.fromJson(
              profile.preferences,
            );
            _initialized = true;
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const SectionHeader('Push notifications'),
              _ToggleCard(
                icon: LucideIcons.bell,
                title: 'Order updates',
                subtitle: 'Status and delivery notifications',
                value: _preferences.orderUpdates,
                onChanged: (v) => _toggle(v, _preferences.promotions),
              ),
              _ToggleCard(
                icon: LucideIcons.tag,
                title: 'Promotions',
                subtitle: 'Offers and station announcements',
                value: _preferences.promotions,
                onChanged: (v) => _toggle(_preferences.orderUpdates, v),
              ),
            ],
          );
        },
      ),
    );
  }
}


class _ToggleCard extends StatelessWidget {
  const _ToggleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.tTitle),
                Text(subtitle, style: context.tBody.copyWith(fontSize: 12)),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}