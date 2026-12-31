import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:urban_ai/core/api.dart';
import 'package:urban_ai/core/friendly_error.dart';
import 'package:urban_ai/core/hotspots.dart';
import 'package:urban_ai/core/places.dart';
import 'package:urban_ai/core/validators.dart';

void main() {
  test('the rules for the account fields match the backend', () {
    expect(validateNationalId('29901011234567'), isNull);
    expect(validateNationalId('2990101123456'), isNotNull);
    expect(validateMobile('01012345678'), isNull);
    expect(validateMobile('02012345678'), isNotNull);
    expect(validateUsername('example.123_x'), isNull);
    expect(validateUsername('has space'), isNotNull);
    expect(validateEmail('someone@example.com'), isNull);
    expect(validateEmail('someone@example'), isNotNull);
    expect(validatePassword('1234567'), isNotNull);
  });

  test('a backend message becomes a clear message', () {
    expect(friendlyError(401, 'Invalid credentials', {}), contains('incorrect'));
    expect(friendlyError(400, 'Request validation failed', {'mobile': 'x'}), contains('mobile number'));
    expect(friendlyError(0, '', {}), contains('server'));
  });

  test('a typed server address becomes a full address', () {
    expect(cleanServerAddress(' 192.168.1.5:3000 '), 'http://192.168.1.5:3000');
    expect(cleanServerAddress('https://urban.example.com/login'), 'https://urban.example.com');
    expect(cleanServerAddress(''), isNull);
    expect(cleanServerAddress('ftp://192.168.1.5'), isNull);
  });

  test('only places inside Egypt are accepted', () {
    final lines = jsonDecode(File('assets/egypt_border.json').readAsStringSync()) as List;
    final border = [
      for (final line in lines) [for (final p in line) LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble())],
    ];
    bool inEgypt(double lat, double lng) => border.any((line) => isInside(line, LatLng(lat, lng)));
    expect(inEgypt(30.0444, 31.2357), isTrue);
    expect(inEgypt(24.0889, 32.8998), isTrue);
    expect(inEgypt(31.7683, 35.2137), isFalse);
    expect(inEgypt(24.7136, 46.6753), isFalse);
  });

  test('three close reports make a hotspot', () {
    report(double lat, double lng) => {'latitude': lat, 'longitude': lng};
    // About 55 meters between each two, so the first and the last meet only through the middle one.
    final close = [report(30.0, 31.0), report(30.0005, 31.0), report(30.001, 31.0)];
    final far = report(30.1, 31.0);
    final result = findHotspots([close[0], far, close[1], close[2]]);
    expect(result.hotspots, [close]);
    expect(result.isolated, [far]);
    expect(radiusOf(close), closeTo(85, 2));
    expect(findHotspots(close.take(2).toList()).hotspots, isEmpty);
  });
}
