import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../core/app_state.dart';
import '../core/places.dart';
import '../core/theme.dart';

const placeZoom = 16.0;

/// Turns the light map into a navy one: bright areas become dark, and dark text becomes light.
const _darkMap = ColorFilter.matrix([
  -0.16, -0.54, -0.05, 0, 218, //
  -0.16, -0.52, -0.05, 0, 228, //
  -0.15, -0.50, -0.02, 0, 230, //
  0, 0, 0, 1, 0,
]);

Marker mapPin(LatLng point, Color color, {String? label, VoidCallback? onTap}) {
  final icon = Icon(Icons.location_on, color: color, size: 40, shadows: const [Shadow(color: Colors.white, blurRadius: 3)]);
  return Marker(
    point: point,
    width: 40,
    height: 40,
    alignment: Alignment.topCenter,
    child: onTap == null ? icon : Semantics(button: true, label: label, child: GestureDetector(onTap: onTap, child: icon)),
  );
}

/// A map of Egypt with zoom buttons. The places around Egypt are covered.
class EgyptMap extends StatefulWidget {
  const EgyptMap({super.key, required this.controller, required this.children, this.center, this.onReady, this.onTap});

  final MapController controller;
  final List<Widget> children;
  final LatLng? center;
  final VoidCallback? onReady;
  final ValueChanged<LatLng>? onTap;

  @override
  State<EgyptMap> createState() => _EgyptMapState();
}

class _EgyptMapState extends State<EgyptMap> {
  List<List<LatLng>> _border = [];

  @override
  void initState() {
    super.initState();
    egyptBorder().then((border) {
      if (mounted) setState(() => _border = border);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_border.isEmpty) return const SizedBox(height: 340);
    final palette = Palette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final egypt = LatLngBounds.fromPoints(_border.expand((line) => line).toList());
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 340,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: FlutterMap(
            mapController: widget.controller,
            options: MapOptions(
              initialCameraFit: widget.center == null ? CameraFit.bounds(minZoom: 5, bounds: egypt, padding: const EdgeInsets.all(8)) : null,
              initialCenter: widget.center ?? const LatLng(26.8, 30.8),
              initialZoom: placeZoom,
              cameraConstraint: CameraConstraint.containCenter(bounds: egypt),
              minZoom: 5,
              maxZoom: 19,
              backgroundColor: palette.soft,
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
              onMapReady: widget.onReady,
              onTap: (_, point) => widget.onTap?.call(point),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.urbanai.urban_ai',
                tileBuilder: dark ? (_, tile, _) => ColorFiltered(colorFilter: _darkMap, child: tile) : null,
              ),
              PolygonLayer(polygons: [
                Polygon(
                  points: const [LatLng(0, 0), LatLng(0, 65), LatLng(55, 65), LatLng(55, 0)],
                  holePointsList: _border,
                  color: palette.page.withValues(alpha: 0.75),
                  borderColor: brand,
                  borderStrokeWidth: 2,
                ),
              ]),
              ...widget.children,
              SimpleAttributionLayer(builder: (_) => const Text('© OpenStreetMap contributors', style: TextStyle(fontSize: 10))),
              Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      _zoomButton(Icons.add, t('Zoom in', 'تكبير'), 1),
                      _zoomButton(Icons.remove, t('Zoom out', 'تصغير'), -1),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _zoomButton(IconData icon, String label, double change) => IconButton.filled(
        tooltip: label,
        style: IconButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white),
        onPressed: () {
          final camera = widget.controller.camera;
          widget.controller.move(camera.center, (camera.zoom + change).clamp(5, 19));
        },
        icon: Icon(icon, size: 20),
      );
}
