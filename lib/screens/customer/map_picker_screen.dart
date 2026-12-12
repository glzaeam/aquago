import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/map/map_config.dart';
import '../../core/theme/app_colors.dart';
import '../../services/location_service.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/map/aqua_map.dart';

class MapPickerScreen extends StatefulWidget {
  const MapPickerScreen({
    super.key,
    this.initial,
  });

  final LatLng? initial;

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  late LatLng _selected =
      widget.initial ?? MapConfig.defaultCenter;
  final MapController _controller = MapController();
  bool _working = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _working = true);
    final permission = await LocationService.instance.ensurePermission();
    if (!mounted) return;
    if (permission != LocationPermissionResult.granted) {
      setState(() => _working = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(LocationService.instance.failureMessage(permission)),
          action: permission == LocationPermissionResult.deniedForever ||
                  permission == LocationPermissionResult.serviceDisabled
              ? SnackBarAction(
                  label: 'Open settings',
                  onPressed: () {
                    if (permission ==
                        LocationPermissionResult.serviceDisabled) {
                      LocationService.instance.openLocationSettings();
                    } else {
                      LocationService.instance.openAppSettings();
                    }
                  },
                )
              : null,
        ),
      );
      return;
    }
    try {
      final position = await LocationService.instance.currentPosition();
      if (!mounted || position == null) return;
      setState(() => _selected = position);
      _controller.move(position, 16);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not get your location. Check GPS and try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pin delivery location')),
      body: Stack(
        fit: StackFit.expand,
        children: [
          AquaMap(
            controller: _controller,
            center: _selected,
            zoom: 16,
            onTap: (_, point) => setState(() => _selected = point),
            markers: [
              AquaMapMarker(
                point: _selected,
                icon: Icons.location_on,
                color: AppColors.primary,
              ),
            ],
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              minimum: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomButton(
                    label: 'Use my current location',
                    isOutlined: true,
                    icon: Icons.my_location,
                    isLoading: _working,
                    onPressed: _useCurrentLocation,
                  ),
                  const SizedBox(height: 10),
                  CustomButton(
                    label: 'Confirm location',
                    onPressed: () =>
                        Navigator.of(context).pop<LatLng>(_selected),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
