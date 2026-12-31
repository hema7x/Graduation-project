import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:urban_ai/core/map_style.dart';
import 'package:urban_ai/core/places.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('all of Egypt fills the box of the map', () async {
    final border = (await egyptBorder()).expand((line) => line);
    final phone = viewOf(border, 360, 360 / 1.12), tablet = viewOf(border, 720, 720 / 1.12);
    expect(phone.zoom, inInclusiveRange(4.2, 4.6));
    expect(tablet.zoom, inInclusiveRange(phone.zoom + 0.95, phone.zoom + 1.1));
    expect(phone.center.latitude, closeTo(27, 0.5));
    expect(phone.center.longitude, closeTo(30.8, 0.5));
  });

  test('a single place can be shown', () {
    final view = viewOf(const [LatLng(30.0444, 31.2357)], 360, 320);
    expect(view.center.latitude, closeTo(30.0444, 0.0001));
    expect(view.center.longitude, closeTo(31.2357, 0.0001));
  });

  test('the map style gets the language, the dark colors and the cover around Egypt', () async {
    final downloaded = jsonEncode({
      'version': 8,
      'sources': {'openmaptiles': {'type': 'vector'}},
      'layers': [
        {'id': 'water', 'type': 'fill', 'paint': {'fill-color': 'white'}},
        {'id': 'label_city', 'type': 'symbol', 'layout': {'text-field': ['get', 'name']}},
        {'id': 'label_country_1', 'type': 'symbol'},
      ],
    });
    final style = jsonDecode(egyptMapStyle(downloaded, await egyptBorder(), dark: true, arabic: true));
    final layers = {for (final layer in style['layers']) layer['id']: layer};
    expect(layers.containsKey('label_country_1'), isFalse);
    expect(layers['water']['paint']['fill-color'], '#0f5069');
    expect(jsonEncode(layers['label_city']['layout']['text-field']), contains('name:ar'));
    expect(layers['outside-egypt']['paint']['fill-color'], seaColor(true));
    final light = jsonDecode(egyptMapStyle(downloaded, await egyptBorder(), dark: false, arabic: false));
    expect(light['layers'][0]['paint']['fill-color'], 'white');
  });
}
