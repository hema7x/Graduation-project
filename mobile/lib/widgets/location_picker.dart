import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../core/app_state.dart';
import '../core/places.dart';
import '../core/theme.dart';
import 'common.dart';
import 'egypt_map.dart';

/// A map of Egypt with a search box. A tap on the map or on a result picks a place.
class LocationPicker extends StatefulWidget {
  const LocationPicker({super.key, required this.position, required this.governorates, required this.onPick});

  final LatLng? position;
  final List<dynamic> governorates;
  final ValueChanged<LatLng> onPick;

  @override
  State<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<LocationPicker> {
  final _map = MapController();
  final _query = TextEditingController();
  List<dynamic> _results = [];
  String? _message;
  bool _ready = false;

  @override
  void didUpdateWidget(LocationPicker old) {
    super.didUpdateWidget(old);
    final position = widget.position;
    if (_ready && position != null && position != old.position) {
      final zoom = _map.camera.zoom;
      _map.move(position, zoom < placeZoom ? placeZoom : zoom);
    }
  }

  @override
  void dispose() {
    _map.dispose();
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final text = _query.text.trim();
    if (text.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() { _message = null; _results = []; });
    final point = RegExp(r'^(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)$').firstMatch(text);
    if (point != null) {
      final lat = double.parse(point[1]!), lng = double.parse(point[2]!);
      if (lat.abs() <= 90 && lng.abs() <= 180) return widget.onPick(LatLng(lat, lng));
    }
    await _find(text, (places) => _results = places);
  }

  Future<void> _goToGovernorate(String name) async {
    setState(() => _message = null);
    await _find('$name Governorate', (places) => _map.move(_pointOf(places.first), 10));
  }

  Future<void> _find(String text, void Function(List<dynamic> places) onFound) async {
    try {
      final places = await searchPlaces(text);
      if (!mounted) return;
      setState(() => places.isEmpty ? _message = t('No results', 'مفيش نتائج') : onFound(places));
    } catch (_) {
      if (mounted) setState(() => _message = t('Search failed', 'البحث فشل'));
    }
  }

  LatLng _pointOf(dynamic place) => LatLng(double.parse(place['lat']), double.parse(place['lon']));

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        TextField(
          controller: _query,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          decoration: InputDecoration(
            hintText: t('Search a place or lat, lng', 'ابحث عن مكان أو إحداثيات'),
            suffixIcon: IconButton(tooltip: t('Search', 'بحث'), onPressed: _search, icon: const Icon(Icons.search)),
          ),
        ),
        if (_results.isNotEmpty)
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final place in _results)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.place_outlined),
                    title: Text(place['display_name'], maxLines: 2, overflow: TextOverflow.ellipsis),
                    onTap: () {
                      setState(() => _results = []);
                      widget.onPick(_pointOf(place));
                    },
                  ),
              ],
            ),
          ),
        DropdownButtonFormField<String>(
          isExpanded: true,
          hint: Text(t('Go to governorate', 'روح لمحافظة')),
          items: [
            for (final g in widget.governorates) DropdownMenuItem(value: g['nameEn'] as String, child: Text(governorateName(g))),
          ],
          onChanged: (name) => _goToGovernorate(name!),
        ),
        if (_message != null) Notice(_message!, type: NoticeType.warning),
        EgyptMap(
          controller: _map,
          center: widget.position,
          onReady: () => _ready = true,
          onTap: widget.onPick,
          children: [
            if (widget.position != null) MarkerLayer(markers: [mapPin(widget.position!, danger)]),
          ],
        ),
      ],
    );
  }
}
