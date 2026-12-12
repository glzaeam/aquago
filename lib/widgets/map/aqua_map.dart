import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/map/map_config.dart';
import '../../core/theme/app_colors.dart';

class AquaMapMarker {
  const AquaMapMarker({
    required this.point,
    required this.icon,
    required this.color,
    this.size = 42,
    this.onTap,
  });

  final LatLng point;
  final IconData icon;
  final Color color;
  final double size;
  final VoidCallback? onTap;
}

class AquaMap extends StatefulWidget {
  const AquaMap({
    super.key,
    this.center = MapConfig.defaultCenter,
    this.zoom = MapConfig.defaultZoom,
    this.fitPoints,
    this.markers = const [],
    this.controller,
    this.onTap,
    this.interactive = true,
    this.height,
  });

  final LatLng center;
  final double zoom;
  final List<LatLng>? fitPoints;
  final List<AquaMapMarker> markers;
  final MapController? controller;
  final void Function(TapPosition, LatLng)? onTap;
  final bool interactive;
  final double? height;

  @override
  State<AquaMap> createState() => _AquaMapState();
}

class _AquaMapState extends State<AquaMap> {
  late final MapController _controller =
      widget.controller ?? MapController();
  bool _tileFailed = false;

  void _recenter() {
    final points = widget.fitPoints;
    if (points != null && points.isNotEmpty) {
      _controller.fitCamera(
        CameraFit.coordinates(
          coordinates: points,
          padding: const EdgeInsets.all(48),
          maxZoom: 16,
          minZoom: MapConfig.minZoom,
        ),
      );
    } else {
      _controller.move(widget.center, widget.zoom);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fit = widget.fitPoints != null && widget.fitPoints!.isNotEmpty
        ? CameraFit.coordinates(
            coordinates: widget.fitPoints!,
            padding: const EdgeInsets.all(48),
            maxZoom: 16,
            minZoom: MapConfig.minZoom,
          )
        : null;
    final map = FlutterMap(
      mapController: _controller,
      options: MapOptions(
        initialCenter: widget.center,
        initialZoom: widget.zoom,
        initialCameraFit: fit,
        minZoom: MapConfig.minZoom,
        maxZoom: MapConfig.maxZoom,
        interactionOptions: InteractionOptions(
          flags: widget.interactive
              ? InteractiveFlag.all
              : InteractiveFlag.none,
        ),
        onTap: widget.onTap,
      ),
      children: [
        TileLayer(
          urlTemplate: MapConfig.tileUrlTemplate,
          subdomains: const ['a', 'b', 'c'],
          userAgentPackageName: MapConfig.userAgentPackageName,
          minZoom: MapConfig.minZoom,
          maxZoom: MapConfig.maxZoom,
          tileProvider: NetworkTileProvider(),
          errorTileCallback: (tile, _, stackTrace) {
            if (!_tileFailed && mounted) setState(() => _tileFailed = true);
          },
        ),
        MarkerLayer(
          markers: [
            for (final marker in widget.markers)
              Marker(
                point: marker.point,
                width: marker.size,
                height: marker.size,
                child: GestureDetector(
                  onTap: marker.onTap,
                  child: Material(
                    color: marker.color,
                    shape: const CircleBorder(),
                    elevation: 3,
                    child: Icon(
                      marker.icon,
                      color: Colors.white,
                      size: marker.size * 0.48,
                    ),
                  ),
                ),
              ),
          ],
        ),
        ExpandableAttributionLayer(
          alignment: Alignment.bottomRight,
          initialExpansionDuration: const Duration(seconds: 3),
          expandedBuilder: (_) => const Text(MapConfig.attributionText),
        ),
      ],
    );

    return SizedBox(
      height: widget.height,
      child: Stack(
        children: [
          widget.height == null
              ? map
              : SizedBox(height: widget.height, child: map),
          Positioned(
            right: 10,
            bottom: 44,
            child: Column(
              children: [
                _MapButton(
                  icon: Icons.my_location,
                  onPressed: _recenter,
                  tooltip: 'Recenter',
                ),
                const SizedBox(height: 6),
                _MapButton(
                  icon: Icons.add,
                  onPressed: () => _controller.move(
                    _controller.camera.center,
                    (_controller.camera.zoom + 1).clamp(
                      MapConfig.minZoom,
                      MapConfig.maxZoom,
                    ),
                  ),
                  tooltip: 'Zoom in',
                ),
                const SizedBox(height: 6),
                _MapButton(
                  icon: Icons.remove,
                  onPressed: () => _controller.move(
                    _controller.camera.center,
                    (_controller.camera.zoom - 1).clamp(
                      MapConfig.minZoom,
                      MapConfig.maxZoom,
                    ),
                  ),
                  tooltip: 'Zoom out',
                ),
              ],
            ),
          ),
          if (_tileFailed)
            Align(
              alignment: Alignment.topCenter,
              child: Container(
                margin: const EdgeInsets.all(8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Map unavailable offline',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({
    required this.icon,
    required this.onPressed,
    required this.tooltip,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: const CircleBorder(),
      elevation: 2,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: AppColors.primary),
      ),
    );
  }
}
