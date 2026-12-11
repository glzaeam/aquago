import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/rider_vehicle.dart';
import '../../services/user_settings_service.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/app_card.dart';
import '../../widgets/section_header.dart';
import '../../core/theme/text_styles.dart';

class RiderContactScreen extends StatefulWidget {
  const RiderContactScreen({super.key});
  @override
  State<RiderContactScreen> createState() => _RiderContactScreenState();
}

class _RiderContactScreenState extends State<RiderContactScreen> {
  final _phone = TextEditingController();
  final _vehicleLabel = TextEditingController();
  final _plate = TextEditingController();
  final _emergencyName = TextEditingController();
  final _emergencyPhone = TextEditingController();
  RiderVehicleType _vehicleType = RiderVehicleType.other;
  bool _initialized = false;
  bool _saving = false;

  @override
  void dispose() {
    _phone.dispose();
    _vehicleLabel.dispose();
    _plate.dispose();
    _emergencyName.dispose();
    _emergencyPhone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    setState(() => _saving = true);
    try {
      await UserSettingsService.instance.updateRiderContact(
        uid: uid,
        phone: _phone.text,
        vehicle: RiderVehicle(
          type: _vehicleType,
          label: _vehicleLabel.text,
          plateNumber: _plate.text,
        ),
        emergencyName: _emergencyName.text,
        emergencyPhone: _emergencyPhone.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Contact details saved')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Contact details')),
      body: AnimatedBuilder(
        animation: UserSettingsService.instance,
        builder: (context, _) {
          final profile = UserSettingsService.instance.profile;
          if (UserSettingsService.instance.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (profile == null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load your contact details.'),
                  TextButton(
                    onPressed: () async {
                      final uid = FirebaseAuth.instance.currentUser?.uid;
                      if (uid != null) {
                        await UserSettingsService.instance.start(uid);
                      }
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }
          if (!_initialized) {
            _phone.text = profile.phone;
            final vehicle = profile.riderVehicle;
            _vehicleType = vehicle.type ?? RiderVehicleType.other;
            _vehicleLabel.text = vehicle.label ?? '';
            _plate.text = vehicle.plateNumber ?? '';
            _emergencyName.text = profile.emergencyContactName ?? '';
            _emergencyPhone.text = profile.emergencyContactPhone ?? '';
            _initialized = true;
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const SectionHeader('Contact'),
              CustomTextField(
                label: 'Phone',
                controller: _phone,
                keyboardType: TextInputType.phone,
              ),
              const SectionHeader('Vehicle'),
              Text('Vehicle type', style: context.tTitle),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final type in RiderVehicleType.values)
                    ChoiceChip(
                      label: Text(type.label),
                      selected: _vehicleType == type,
                      onSelected: (_) => setState(() => _vehicleType = type),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              CustomTextField(
                label: 'Vehicle description',
                hint: 'For example, Honda XRM 125, blue',
                controller: _vehicleLabel,
                maxLength: 60,
              ),
              const SizedBox(height: 12),
              CustomTextField(
                label: 'Plate number',
                controller: _plate,
                maxLength: 12,
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.capacityGallons == null
                          ? 'Capacity not set yet'
                          : 'Capacity: ${profile.capacityGallons} 5-gallon containers',
                      style: context.tTitle,
                    ),
                    Text(
                      'Set by the station owner',
                      style: context.tBody.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SectionHeader('Emergency contact'),
              CustomTextField(
                label: 'Emergency contact name',
                controller: _emergencyName,
              ),
              const SizedBox(height: 12),
              CustomTextField(
                label: 'Emergency contact phone',
                controller: _emergencyPhone,
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 20),
              CustomButton(label: 'Save', isLoading: _saving, onPressed: _save),
            ],
          );
        },
      ),
    );
  }
}