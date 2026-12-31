import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'app_state.dart';

/// A place chosen on the map. [governorate] is null when the place is not in a known governorate.
class Place {
  const Place({required this.point, required this.address, this.governorate, this.district = ''});

  final LatLng point;
  final String address;
  final Map<String, dynamic>? governorate;
  final String district;
}

String describePoint(LatLng point) => '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}';

// The place service refuses apps that do not say their name. A browser says its own.
const _appName = kIsWeb ? <String, String>{} : {'User-Agent': 'UrbanAI/1.0 (com.urbanai.urban_ai)'};

Future<dynamic> _nominatim(String path, Map<String, String> query) async {
  final response = await http
      .get(Uri.https('nominatim.openstreetmap.org', path, {'format': 'json', ...query}), headers: _appName)
      .timeout(const Duration(seconds: 15));
  if (response.statusCode != 200) throw Exception('The place service is not available');
  return jsonDecode(utf8.decode(response.bodyBytes));
}

Future<List<dynamic>> searchPlaces(String text) async =>
    await _nominatim('/search', {'countrycodes': 'eg', 'limit': '5', 'accept-language': app.lang, 'q': text});

/// Finds the address, the district and the governorate of a point.
Future<Place> findPlace(LatLng point, List<dynamic> governorates) async {
  Future<dynamic> reverse(String lang) => _nominatim('/reverse', {
        'addressdetails': '1',
        'lat': '${point.latitude}',
        'lon': '${point.longitude}',
        'accept-language': lang,
      });

  final arabic = await reverse('ar');
  final shown = app.arabic ? arabic : await reverse(app.lang);
  final state = _normalize(arabic['address']?['state'] ?? '');
  final address = shown['address'] ?? const {};
  return Place(
    point: point,
    address: shown['display_name'] ?? describePoint(point),
    governorate: governorates.cast<Map<String, dynamic>?>()
        .firstWhere((g) => state.contains(_normalize(g!['nameAr'])), orElse: () => null),
    district: address['city'] ?? address['town'] ?? address['county'] ?? '',
  );
}

String _normalize(String text) =>
    text.replaceAll(RegExp('[أإآ]'), 'ا').replaceAll('ة', 'ه').replaceAll('ى', 'ي');

List<List<LatLng>>? _border;

/// The border of Egypt, as one or more closed lines.
Future<List<List<LatLng>>> egyptBorder() async => _border ??= [
      for (final line in jsonDecode(await rootBundle.loadString('assets/egypt_border.json')))
        [for (final point in line) LatLng((point[0] as num).toDouble(), (point[1] as num).toDouble())],
    ];

Future<bool> isInEgypt(LatLng point) async => (await egyptBorder()).any((line) => isInside(line, point));

bool isInside(List<LatLng> border, LatLng point) {
  var inside = false;
  for (var i = 0; i < border.length; i++) {
    final a = border[i];
    final b = border[(i + 1) % border.length];
    if ((a.latitude > point.latitude) != (b.latitude > point.latitude) &&
        point.longitude <
            (b.longitude - a.longitude) * (point.latitude - a.latitude) / (b.latitude - a.latitude) + a.longitude) {
      inside = !inside;
    }
  }
  return inside;
}
