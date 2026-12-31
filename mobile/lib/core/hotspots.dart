import 'dart:math';

import 'package:latlong2/latlong.dart';

/// Reports this close to each other, in meters, are one hotspot.
const hotspotDistance = 100.0;
const hotspotMinReports = 3;

const _distance = Distance();

LatLng pointOf(dynamic report) => LatLng((report['latitude'] as num).toDouble(), (report['longitude'] as num).toDouble());

/// Groups close reports with DBSCAN, as on the website.
({List<List<dynamic>> hotspots, List<dynamic> isolated}) findHotspots(List<dynamic> reports) {
  const noise = -1;
  final points = reports.map(pointOf).toList();
  final groups = List<int?>.filled(points.length, null);
  List<int> near(int i) => [for (var j = 0; j < points.length; j++) if (_distance(points[i], points[j]) <= hotspotDistance) j];

  var count = 0;
  for (var i = 0; i < points.length; i++) {
    if (groups[i] != null) continue;
    final neighbors = near(i);
    if (neighbors.length < hotspotMinReports) {
      groups[i] = noise;
      continue;
    }
    groups[i] = count;
    final queue = [...neighbors];
    while (queue.isNotEmpty) {
      final j = queue.removeLast();
      final group = groups[j];
      if (group == null || group == noise) groups[j] = count;
      if (group != null) continue;
      final more = near(j);
      if (more.length >= hotspotMinReports) queue.addAll(more);
    }
    count++;
  }
  List<dynamic> of(int group) => [for (final (i, report) in reports.indexed) if (groups[i] == group) report];
  return (hotspots: [for (var group = 0; group < count; group++) of(group)], isolated: of(noise));
}

LatLng centerOf(List<dynamic> reports) {
  final points = reports.map(pointOf);
  double average(double Function(LatLng) value) => points.map(value).reduce((a, b) => a + b) / reports.length;
  return LatLng(average((p) => p.latitude), average((p) => p.longitude));
}

/// A circle around all the reports, with a little space.
double radiusOf(List<dynamic> reports) {
  final center = centerOf(reports);
  return reports.map((report) => _distance(center, pointOf(report)).toDouble()).reduce(max) + 30;
}
