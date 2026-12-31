import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

const _styleUrl = 'https://tiles.openfreemap.org/styles/liberty';
final _outsideLabels = RegExp('country|disputed');

// Dark mode colors, as on the website: the first rule that matches a layer's name is used.
final _darkColors = [
  (RegExp('^background'), '#22454f'),
  (RegExp('waterway'), '#2f9cc4'),
  (RegExp('water'), '#0f5069'),
  (RegExp('building'), '#2f4f5c'),
  (RegExp(r'wood|grass|park|pitch|track$|cemetery'), '#24504a'),
  (RegExp('sand'), '#3a4a45'),
  (RegExp('hospital'), '#4d3f4b'),
  (RegExp('school'), '#3f4a4f'),
  (RegExp('residential'), '#284450'),
  (RegExp('aeroway'), '#35525e'),
  (RegExp('casing'), '#14272f'),
  (RegExp('motorway'), '#d9964a'),
  (RegExp('trunk_primary'), '#c2a252'),
  (RegExp('secondary_tertiary'), '#7f9aa4'),
  (RegExp('rail'), '#6c848e'),
  (RegExp('road|bridge|tunnel'), '#58747f'),
  (RegExp('boundary'), '#5b8590'),
];

String? _downloaded;

/// The map drawing rules of OpenFreeMap, the same ones the website uses. Downloaded once.
Future<String> downloadMapStyle() async {
  if (_downloaded case final style?) return style;
  final response = await http.get(Uri.parse(_styleUrl)).timeout(const Duration(seconds: 15));
  if (response.statusCode != 200) throw Exception('The map style is not available');
  return _downloaded = utf8.decode(response.bodyBytes);
}

String seaColor(bool dark) => dark ? '#0f5069' : '#9ebdff';

/// Changes the downloaded style: names in the language of the app, dark colors,
/// and everything around Egypt covered with the color of the sea.
String egyptMapStyle(String downloaded, List<List<LatLng>> border, {required bool dark, required bool arabic}) {
  final Map<String, dynamic> style = jsonDecode(downloaded);
  final layers = (style['layers'] as List).cast<Map<String, dynamic>>()
    ..removeWhere((layer) => _outsideLabels.hasMatch(layer['id']));

  for (final layer in layers) {
    final String id = layer['id'];
    final Map<String, dynamic> layout = layer['layout'] ??= <String, dynamic>{};
    if (jsonEncode(layout['text-field'] ?? '').contains('name')) {
      layout['text-field'] = ['coalesce', ['get', arabic ? 'name:ar' : 'name:en'], ['get', 'name']];
    }
    // City names go under their dot, so the coast does not cut the northern ones.
    if (id.startsWith('label_city')) {
      layout['text-anchor'] = 'top';
      layout['text-offset'] = [0, 0.3];
    }
    if (dark) _applyDarkColors(layer);
  }

  final rings = [for (final line in border) [for (final point in _closed(line)) _position(point)]];
  final line = dark ? '#2dd4bf' : '#0b6b6b';
  (style['sources'] as Map<String, dynamic>)
    ..['outside-egypt'] = _source({
      'type': 'Polygon',
      'coordinates': [[[0, 0], [65, 0], [65, 55], [0, 55], [0, 0]], ...rings],
    })
    ..['egypt-border'] = _source({'type': 'MultiLineString', 'coordinates': rings})
    ..['red-sea'] = _source({'type': 'Point', 'coordinates': [36.1, 25.9]});
  layers.addAll([
    {'id': 'outside-egypt', 'type': 'fill', 'source': 'outside-egypt', 'paint': {'fill-color': seaColor(dark), 'fill-antialias': false}},
    {
      'id': 'egypt-border-glow', 'type': 'line', 'source': 'egypt-border',
      'paint': {'line-color': line, 'line-width': 8, 'line-blur': 7, 'line-opacity': 0.55},
    },
    {'id': 'egypt-border', 'type': 'line', 'source': 'egypt-border', 'layout': {'line-join': 'round'}, 'paint': {'line-color': line, 'line-width': 2}},
    {
      'id': 'red-sea', 'type': 'symbol', 'source': 'red-sea',
      'layout': {
        'text-field': arabic ? 'البحر\nالأحمر' : 'Red\nSea',
        'text-font': ['Noto Sans Italic'],
        'text-size': 13,
        'text-allow-overlap': true,
      },
      'paint': {'text-color': dark ? '#a5dcf0' : '#1d4e89'},
    },
  ]);
  return jsonEncode({...style, 'layers': layers});
}

/// Plain pictures of the map, for when the modern map cannot be downloaded.
final simpleMapStyle = jsonEncode({
  'version': 8,
  'glyphs': 'https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf',
  'sources': {
    'pictures': {'type': 'raster', 'tileSize': 256, 'maxzoom': 19, 'tiles': ['https://tile.openstreetmap.org/{z}/{x}/{y}.png']},
  },
  'layers': [{'id': 'pictures', 'type': 'raster', 'source': 'pictures'}],
});

void _applyDarkColors(Map<String, dynamic> layer) {
  final Map<String, dynamic> paint = layer['paint'] ??= <String, dynamic>{};
  final String type = layer['type'];
  if (type == 'symbol') {
    paint.addAll({'text-color': '#eaf4f5', 'text-halo-color': '#14262e', 'text-halo-width': 1.4, 'text-halo-blur': 0});
  } else if (type == 'raster') {
    paint.addAll({'raster-brightness-max': 0.35, 'raster-saturation': -0.6, 'raster-opacity': 0.15});
  } else if (paint['fill-pattern'] == null) {
    for (final (name, color) in _darkColors) {
      if (!name.hasMatch(layer['id'])) continue;
      paint['$type-color'] = color;
      break;
    }
  }
}

Map<String, dynamic> _source(Map<String, dynamic> geometry) => {
      'type': 'geojson',
      'data': {'type': 'Feature', 'properties': <String, dynamic>{}, 'geometry': geometry},
    };

List<LatLng> _closed(List<LatLng> line) => line.first == line.last ? line : [...line, line.first];

List<double> _position(LatLng point) => [point.longitude, point.latitude];

/// A place on the flat map of the world, where the whole world is 1 wide.
Point<double> _onFlatMap(LatLng point) {
  final sine = sin(point.latitudeInRad);
  return Point(point.longitude / 360 + 0.5, 0.5 - log((1 + sine) / (1 - sine)) / (4 * pi));
}

/// The center and the zoom that show all the [points] in a box of this size.
({LatLng center, double zoom}) viewOf(Iterable<LatLng> points, double width, double height, {double margin = 6}) {
  final flat = points.map(_onFlatMap);
  final left = flat.map((p) => p.x).reduce(min), right = flat.map((p) => p.x).reduce(max);
  final top = flat.map((p) => p.y).reduce(min), bottom = flat.map((p) => p.y).reduce(max);
  final scale = min((width - 2 * margin) / max(right - left, 1e-9), (height - 2 * margin) / max(bottom - top, 1e-9));
  final latitude = 2 * atan(exp((0.5 - (top + bottom) / 2) * 2 * pi)) - pi / 2;
  // MapLibre draws the whole world 512 wide at zoom 0.
  return (center: LatLng(latitude * 180 / pi, ((left + right) / 2 - 0.5) * 360), zoom: log(scale / 512) / ln2);
}
