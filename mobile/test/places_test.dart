import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:urban_ai/core/places.dart';

void main() {
  test('the app says its name to the place service, and finds the governorate', () async {
    final names = <String?>[];
    final client = MockClient((request) async {
      names.add(request.headers['User-Agent']);
      return http.Response.bytes(utf8.encode(jsonEncode({
        'display_name': 'Tahrir Square, Cairo',
        'address': {'state': 'القاهرة', 'city': 'Cairo'},
      })), 200);
    });
    final place = await http.runWithClient(
      () => findPlace(const LatLng(30.0444, 31.2357), [{'id': 1, 'nameEn': 'Cairo', 'nameAr': 'القاهرة'}]),
      () => client,
    );
    expect(names, everyElement(startsWith('UrbanAI/')));
    expect(place.address, 'Tahrir Square, Cairo');
    expect(place.governorate?['id'], 1);
  });
}
