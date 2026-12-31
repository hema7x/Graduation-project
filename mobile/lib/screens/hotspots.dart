import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/hotspots.dart';
import '../core/labels.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/egypt_map.dart';

class HotspotsPage extends StatelessWidget {
  const HotspotsPage({super.key});

  @override
  Widget build(BuildContext context) => DataPage<List<dynamic>>(
        load: () async => await api('/admin/reports/hotspots'),
        refreshEvery: const Duration(seconds: 10),
        builder: (context, reports, _) => _Hotspots(reports),
      );
}

class _Hotspots extends StatefulWidget {
  const _Hotspots(this.reports);

  final List<dynamic> reports;

  @override
  State<_Hotspots> createState() => _HotspotsState();
}

class _HotspotsState extends State<_Hotspots> {
  final _map = MapController();
  bool _ready = false;
  String _type = '';
  bool _showIsolated = true;
  List<dynamic> _selected = [];
  List<dynamic> _reports = [];
  List<List<dynamic>> _hotspots = [];
  List<dynamic> _isolated = [];

  @override
  void initState() {
    super.initState();
    _group();
  }

  @override
  void didUpdateWidget(_Hotspots old) {
    super.didUpdateWidget(old);
    if (old.reports == widget.reports) return;
    final before = _places();
    _group();
    // The map stays where the user moved it, unless there are new places.
    if (_places() != before) _showAll();
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  String _places() => _reports.map((r) => '${r['id']}:${pointOf(r)}').join('|');

  void _group() {
    _reports = widget.reports
        .where((r) => r['latitude'] != null && r['longitude'] != null && r['status'] != 'REJECTED' && (_type.isEmpty || r['issueType'] == _type))
        .toList();
    final groups = findHotspots(_reports);
    _hotspots = groups.hotspots;
    _isolated = groups.isolated;
  }

  void _showAll() {
    if (!_ready || _reports.isEmpty) return;
    final points = _reports.map(pointOf).toList();
    if (points.toSet().length == 1) {
      _map.move(points.first, 15);
    } else {
      _map.fitCamera(CameraFit.coordinates(coordinates: points, padding: const EdgeInsets.fromLTRB(36, 60, 56, 36), maxZoom: 15));
    }
  }

  void _select(List<dynamic> reports) => setState(() => _selected = reports);

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final shown = [..._hotspots.expand((group) => group), if (_showIsolated) ..._isolated];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        ChoicePills(
          options: {'': t('All', 'الكل'), for (final type in issueTypes) type: issueLabel(type)},
          value: _type,
          onChanged: (type) {
            setState(() { _type = type; _selected = []; _group(); });
            _showAll();
          },
        ),
        EgyptMap(
          controller: _map,
          onReady: () {
            _ready = true;
            WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _showAll(); });
          },
          children: [
            CircleLayer(circles: [
              for (final group in _hotspots)
                CircleMarker(
                  point: centerOf(group),
                  radius: radiusOf(group),
                  useRadiusInMeter: true,
                  color: danger.withValues(alpha: 0.18),
                  borderColor: danger,
                  borderStrokeWidth: 2,
                ),
            ]),
            MarkerLayer(markers: [
              for (final r in shown) mapPin(pointOf(r), issueColor(r['issueType']), label: r['code'], onTap: () => _select([r])),
            ]),
          ],
        ),
        SwitchListTile(
          value: _showIsolated,
          onChanged: (value) => setState(() => _showIsolated = value),
          contentPadding: EdgeInsets.zero,
          title: Text(t('Show isolated reports', 'اعرض البلاغات المنفردة'), style: const TextStyle(fontSize: 14)),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${_hotspots.length} ${t('hotspots', 'نقطة ساخنة')} · ${_isolated.length} ${t('isolated', 'منفردة')}', style: appText(fontWeight: FontWeight.w700)),
              Text(
                t('A hotspot is $hotspotMinReports reports or more within ${hotspotDistance.round()} m.', 'النقطة الساخنة يعني $hotspotMinReports بلاغات أو أكتر في حدود ${hotspotDistance.round()} متر.'),
                style: TextStyle(color: palette.muted, fontSize: 12),
              ),
            ],
          ),
        ),
        for (final (i, group) in _hotspots.indexed)
          AppCard(
            child: Row(
              children: [
                CircleAvatar(backgroundColor: brand, foregroundColor: Colors.white, radius: 16, child: Text('${i + 1}')),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${group.length} ${t('reports', 'بلاغ')}', style: appText(fontWeight: FontWeight.w700)),
                      Text(isolated(group.first['streetOrLandmark']), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: palette.muted, fontSize: 12)),
                    ],
                  ),
                ),
                OutlinedButton(
                  onPressed: () { _map.move(centerOf(group), 17); _select(group); },
                  child: Text(t('Zoom to', 'تكبير')),
                ),
              ],
            ),
          ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              CardTitle(t('Reports', 'البلاغات')),
              if (_selected.isEmpty)
                Text(t('Tap a pin, or zoom to a hotspot, to list its reports', 'اضغط على دبوس، أو كبّر على نقطة ساخنة، عشان تشوف بلاغاتها'), style: TextStyle(color: palette.muted, fontSize: 12)),
              for (final r in _selected)
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [Text('${r['code']} · ${issueLabel(r['issueType'])}'), Pill.status(r['status'])],
                ),
            ],
          ),
        ),
      ],
    );
  }
}
