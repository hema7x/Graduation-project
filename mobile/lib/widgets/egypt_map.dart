import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'package:material_ui/material_ui.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../core/app_state.dart';
import '../core/map_style.dart';
import '../core/places.dart';
import '../core/theme.dart';

const placeZoom = 15.0;
const _maxZoom = 18.0;

class MapPin {
  const MapPin(this.point, this.color, {this.onTap});

  final LatLng point;
  final Color color;
  final VoidCallback? onTap;
}

/// A circle on the ground. [radius] is in meters.
class MapCircle {
  const MapCircle(this.center, this.radius, this.color);

  final LatLng center;
  final double radius;
  final Color color;
}

/// Moves an [EgyptMap] from outside it.
class EgyptMapController {
  _EgyptMapState? _state;

  /// Shows a place. A map that is already closer than [zoom] keeps its zoom when [keepCloser] is true.
  void move(LatLng point, double zoom, {bool keepCloser = false}) =>
      _state?._move(point, keepCloser ? max(zoom, _state!._zoom) : zoom);

  void showAll(List<LatLng> points) => _state?._showAll(points);
}

/// A map of Egypt only, with zoom buttons. It looks like the map of the website.
class EgyptMap extends StatefulWidget {
  const EgyptMap({super.key, required this.controller, this.pins = const [], this.circles = const [], this.center, this.onReady, this.onTap});

  final EgyptMapController controller;
  final List<MapPin> pins;
  final List<MapCircle> circles;
  final LatLng? center;
  final VoidCallback? onReady;
  final ValueChanged<LatLng>? onTap;

  @override
  State<EgyptMap> createState() => _EgyptMapState();
}

class _EgyptMapState extends State<EgyptMap> {
  ml.MapLibreMapController? _map;
  List<List<LatLng>> _border = [];
  String? _downloaded;
  String? _style;
  (bool, bool)? _styleFor;
  Size _size = Size.zero;
  ({LatLng center, double zoom}) _whole = (center: const LatLng(26.8, 30.8), zoom: 4);
  double _zoom = 0;
  bool _showsWhole = true;
  bool _drawn = false;
  final _pinImages = <String>{};

  @override
  void initState() {
    super.initState();
    widget.controller._state = this;
    _showsWhole = widget.center == null;
    _load();
  }

  Future<void> _load() async {
    final border = await egyptBorder();
    String? downloaded;
    try {
      downloaded = await downloadMapStyle();
    } catch (_) {
      // The simple map is shown.
    }
    if (mounted) setState(() { _border = border; _downloaded = downloaded; });
  }

  @override
  void didUpdateWidget(EgyptMap old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) widget.controller._state = this;
    if (_drawn) _updateDrawings();
  }

  @override
  void dispose() {
    if (widget.controller._state == this) widget.controller._state = null;
    super.dispose();
  }

  // ---- Moving

  void _move(LatLng point, double zoom) {
    _zoom = max(zoom, _whole.zoom).clamp(0, _maxZoom);
    _map?.moveCamera(ml.CameraUpdate.newLatLngZoom(ml.LatLng(point.latitude, point.longitude), _zoom));
    _updateWhole();
  }

  void _showAll(List<LatLng> points) {
    if (points.isEmpty || _size.isEmpty) return;
    final view = viewOf(points, _size.width, _size.height, margin: 48);
    _move(view.center, min(view.zoom, 14));
  }

  void _showWhole() => _move(_whole.center, _whole.zoom);

  void _onCameraMove(ml.CameraPosition camera) {
    _zoom = camera.zoom;
    _updateWhole();
  }

  void _updateWhole() {
    final whole = _zoom <= _whole.zoom + 0.02;
    if (whole != _showsWhole && mounted) setState(() => _showsWhole = whole);
  }

  /// Finds the zoom that makes Egypt fill the box, at first and after the screen turns.
  void _fit(Size size) {
    if (size == _size) return;
    final first = _size.isEmpty;
    _size = size;
    _whole = viewOf(_border.expand((line) => line), size.width, size.height);
    if (first) {
      _zoom = widget.center == null ? _whole.zoom : placeZoom;
    } else if (_showsWhole) {
      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _showWhole(); });
    }
  }

  // ---- Pins and circles

  Future<void> _onStyleLoaded() async {
    final map = _map;
    if (map == null) return;
    _drawn = false;
    _pinImages.clear();
    await _addPinImages(map);
    await map.addGeoJsonSource('circles', _circles());
    await map.addFillLayer('circles', 'circles-fill', const ml.FillLayerProperties(fillColor: ['get', 'color'], fillOpacity: 0.18), enableInteraction: false);
    await map.addLineLayer('circles', 'circles-line', const ml.LineLayerProperties(lineColor: ['get', 'color'], lineWidth: 2), enableInteraction: false);
    await map.addGeoJsonSource('pins', _pins());
    await map.addSymbolLayer('pins', 'pins', const ml.SymbolLayerProperties(
      iconImage: ['get', 'image'], iconAnchor: 'bottom', iconAllowOverlap: true, iconIgnorePlacement: true,
    ));
    if (!mounted) return;
    final first = !_drawn;
    _drawn = true;
    await _updateDrawings(); // They may have changed while the map was loading.
    if (first && mounted) widget.onReady?.call();
  }

  Future<void> _updateDrawings() async {
    final map = _map;
    if (map == null) return;
    try {
      await _addPinImages(map);
      await map.setGeoJsonSource('circles', _circles());
      await map.setGeoJsonSource('pins', _pins());
    } catch (error) {
      // The map is changing its style. It draws them again when it finishes.
      debugPrint('$error');
    }
  }

  Map<String, dynamic> _circles() => _features([
        for (final circle in widget.circles)
          ({'color': _hex(circle.color)}, 'Polygon', [
            [
              for (var angle = 0; angle <= 360; angle += 6) _position(const Distance().offset(circle.center, circle.radius, angle % 360)),
            ],
          ]),
      ]);

  Map<String, dynamic> _pins() =>
      _features([for (final pin in widget.pins) ({'image': 'pin-${_hex(pin.color)}'}, 'Point', _position(pin.point))]);

  Map<String, dynamic> _features(List<(Map<String, dynamic>, String, List<dynamic>)> shapes) => {
        'type': 'FeatureCollection',
        'features': [
          for (final (i, (properties, type, coordinates)) in shapes.indexed)
            {'type': 'Feature', 'id': i, 'properties': properties, 'geometry': {'type': type, 'coordinates': coordinates}},
        ],
      };

  List<double> _position(LatLng point) => [point.longitude, point.latitude];

  String _hex(Color color) => '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  Future<void> _addPinImages(ml.MapLibreMapController map) async {
    final ratio = kIsWeb ? 1.0 : MediaQuery.devicePixelRatioOf(context);
    for (final color in {for (final pin in widget.pins) pin.color}) {
      final name = 'pin-${_hex(color)}';
      if (_pinImages.add(name)) await map.addImage(name, await _drawPin(color, ratio));
    }
  }

  void _onPinTap(Point<double> _, ml.LatLng _, String id, String layer, ml.Annotation? _) {
    final i = int.tryParse(id);
    if (layer == 'pins' && i != null && i < widget.pins.length) widget.pins[i].onTap?.call();
  }

  // ---- The page

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final sea = Color(int.parse('ff${seaColor(dark).substring(1)}', radix: 16));
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;
    if (_border.isNotEmpty && _styleFor != (dark, app.arabic)) {
      _styleFor = (dark, app.arabic);
      final downloaded = _downloaded;
      _style = downloaded == null ? null : egyptMapStyle(downloaded, _border, dark: dark, arabic: app.arabic);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: LayoutBuilder(
        builder: (context, box) {
          // The box has the same proportions as Egypt, so Egypt fills it.
          final size = Size(box.maxWidth, min(box.maxWidth / 1.12, maxHeight));
          if (_border.isNotEmpty) _fit(size);
          return Container(
            height: size.height,
            color: sea,
            child: _border.isEmpty
                ? const Center(child: CircularProgressIndicator(color: Colors.white))
                : Directionality(
                    textDirection: TextDirection.ltr,
                    child: Stack(children: [
                      Positioned.fill(child: _mapView()),
                      Positioned(top: 8, right: 8, child: PointerInterceptor(child: _buttons())), // Without it, a click also reaches the map in a browser.
                      Positioned(bottom: 0, right: 0, child: _credits(dark)),
                    ]),
                  ),
          );
        },
      ),
    );
  }

  Widget _mapView() {
    final start = widget.center ?? _whole.center;
    return ml.MapLibreMap(
      styleString: _style ?? simpleMapStyle,
      initialCameraPosition: ml.CameraPosition(target: ml.LatLng(start.latitude, start.longitude), zoom: _zoom),
      minMaxZoomPreference: ml.MinMaxZoomPreference(_whole.zoom, _maxZoom),
      cameraTargetBounds: ml.CameraTargetBounds(_egyptBounds()),
      trackCameraPosition: true,
      rotateGesturesEnabled: false,
      tiltGesturesEnabled: false,
      compassEnabled: false,
      attributionEnabled: false,
      // The whole map stays still, so a swipe on it scrolls the page.
      scrollGesturesEnabled: !_showsWhole,
      gestureRecognizers: {if (!_showsWhole) Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new)},
      onMapCreated: (map) {
        _map = map;
        map.onFeatureTapped.add(_onPinTap);
      },
      onStyleLoadedCallback: _onStyleLoaded,
      onCameraMove: _onCameraMove,
      onMapClick: (_, point) => widget.onTap?.call(LatLng(point.latitude, point.longitude)),
    );
  }

  ml.LatLngBounds _egyptBounds() {
    final points = _border.expand((line) => line);
    final lats = points.map((p) => p.latitude), lngs = points.map((p) => p.longitude);
    return ml.LatLngBounds(
      southwest: ml.LatLng(lats.reduce(min), lngs.reduce(min)),
      northeast: ml.LatLng(lats.reduce(max), lngs.reduce(max)),
    );
  }

  Widget _buttons() => Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          _button(Icons.add, t('Zoom in', 'تكبير'), () => _zoomBy(1)),
          _button(Icons.remove, t('Zoom out', 'تصغير'), _showsWhole ? null : () => _zoomBy(-1)),
          if (!_showsWhole) _button(Icons.zoom_out_map, t('All Egypt', 'كل مصر'), _showWhole),
        ],
      );

  void _zoomBy(double change) {
    final zoom = _zoom + change;
    if (zoom <= _whole.zoom) return _showWhole();
    final target = _map?.cameraPosition?.target;
    if (target != null) _move(LatLng(target.latitude, target.longitude), zoom);
  }

  Widget _button(IconData icon, String label, VoidCallback? onPressed) => IconButton.filled(
        tooltip: label,
        style: IconButton.styleFrom(
          backgroundColor: brand,
          foregroundColor: Colors.white,
          disabledBackgroundColor: brand.withValues(alpha: 0.45),
          disabledForegroundColor: Colors.white70,
        ),
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
      );

  Widget _credits(bool dark) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        color: dark ? const Color(0xCC1A2B33) : const Color(0xCCFFFFFF),
        child: Text(
          _style == null ? '© OpenStreetMap contributors' : '© OpenStreetMap contributors, OpenMapTiles, OpenFreeMap',
          style: TextStyle(fontSize: 8, color: dark ? const Color(0xFFE6EEF0) : navy),
        ),
      );
}

/// Draws the pin of the website as a picture, because the map takes only pictures.
Future<Uint8List> _drawPin(Color color, double ratio) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(ratio * 1.1);
  final shape = Path()
    ..moveTo(16, 1)
    ..cubicTo(7.7, 1, 1, 7.7, 1, 16)
    ..cubicTo(1, 27, 16, 43, 16, 43)
    ..cubicTo(16, 43, 31, 27, 31, 16)
    ..cubicTo(31, 7.7, 24.3, 1, 16, 1)
    ..close();
  canvas
    ..drawPath(shape, Paint()..color = color)
    ..drawPath(shape, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 2)
    ..drawCircle(const Offset(16, 16), 6, Paint()..color = Colors.white);
  final image = await recorder.endRecording().toImage((32 * ratio * 1.1).ceil(), (44 * ratio * 1.1).ceil());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}
