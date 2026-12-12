import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';

import '../../models/settings_validators.dart';
import '../../services/station_settings_service.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../customer/map_picker_screen.dart';

class StationInformationScreen extends StatefulWidget {
  const StationInformationScreen({super.key});
  @override
  State<StationInformationScreen> createState() =>
      _StationInformationScreenState();
}

class _StationInformationScreenState extends State<StationInformationScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  bool _initialized = false;
  bool _saving = false;
  LatLng? _stationPin;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final service = StationSettingsService.instance;
    setState(() => _saving = true);
    try {
      await service.save(
        service.settings.copyWith(
          name: _name.text,
          address: _address.text,
          phone: normalizePhone(_phone.text),
          email: _email.text,
          latitude: _stationPin?.latitude,
          longitude: _stationPin?.longitude,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Station information saved')),
      );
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
      appBar: AppBar(title: const Text('Station information')),
      body: AnimatedBuilder(
        animation: StationSettingsService.instance,
        builder: (context, _) {
          final service = StationSettingsService.instance;
          if (service.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!_initialized) {
            _name.text = service.settings.name;
            _address.text = service.settings.address;
            _phone.text = service.settings.phone;
            _email.text = service.settings.email;
            _stationPin = service.settings.latitude != null &&
                    service.settings.longitude != null
                ? LatLng(
                    service.settings.latitude!,
                    service.settings.longitude!,
                  )
                : null;
            _initialized = true;
          }
          return Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                CustomTextField(
                  label: 'Station name',
                  controller: _name,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a station name'
                      : null,
                ),
                const SizedBox(height: 12),
                CustomTextField(
                  label: 'Address',
                  controller: _address,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a station address'
                      : null,
                ),
                const SizedBox(height: 12),
                CustomTextField(
                  label: 'Phone',
                  controller: _phone,
                  validator: validatePhone,
                ),
                const SizedBox(height: 12),
                CustomTextField(
                  label: 'Email (optional)',
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 12),
                CustomButton(
                  label: _stationPin == null
                      ? 'Set station location'
                      : 'Change station location',
                  isOutlined: true,
                  icon: Icons.location_on,
                  onPressed: () async {
                    final result = await Navigator.of(context).push<LatLng>(
                      MaterialPageRoute(
                        builder: (_) => MapPickerScreen(initial: _stationPin),
                      ),
                    );
                    if (result != null && mounted) {
                      setState(() => _stationPin = result);
                    }
                  },
                ),
                const SizedBox(height: 16),
                CustomButton(
                  label: 'Save',
                  isLoading: _saving,
                  onPressed: _save,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
