import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/labels.dart';
import '../core/photo.dart';
import '../core/places.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/location_picker.dart';

enum _Step { photo, details, ai, duplicates, review, done }

/// A new report in six steps, as on the website.
class NewReportPage extends StatefulWidget {
  const NewReportPage({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<NewReportPage> createState() => _NewReportPageState();
}

class _NewReportPageState extends State<NewReportPage> {
  final _landmark = TextEditingController();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _scroll = ScrollController();
  _Step _step = _Step.photo;
  List<dynamic> _governorates = [];
  Uint8List? _photo;
  Place? _place;
  Map<String, dynamic>? _ai;
  Map<String, dynamic>? _result;
  bool _agreed = false;
  bool _busy = false;
  String? _error;
  // Only the answer for the latest chosen place is used.
  int _latestPick = 0;

  @override
  void initState() {
    super.initState();
    _loadGovernorates().ignore();
  }

  @override
  void dispose() {
    _landmark.dispose();
    _title.dispose();
    _description.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadGovernorates() async {
    final list = await api('/governorates');
    if (mounted) setState(() => _governorates = list);
  }

  void _goTo(_Step step) {
    setState(() { _step = step; _error = null; });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// Runs a request with the buttons disabled, and shows its error.
  Future<void> _run(Future<void> Function() action) async {
    setState(() { _busy = true; _error = null; });
    try {
      await action();
    } on ApiError catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on PhotoError catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _choosePhoto(ImageSource source) => _run(() async {
        final photo = await pickPhoto(source);
        if (photo != null && mounted) setState(() => _photo = photo);
      });

  Future<void> _pick(LatLng point) async {
    final pick = ++_latestPick;
    bool current() => mounted && pick == _latestPick;
    if (!await isInEgypt(point)) {
      if (current()) setState(() => _error = t('Choose a place inside Egypt', 'اختار مكان جوه مصر'));
      return;
    }
    if (!current()) return;
    setState(() { _place = Place(point: point, address: describePoint(point)); _error = null; });
    try {
      if (_governorates.isEmpty) await _loadGovernorates();
      final place = await findPlace(point, _governorates);
      if (!current()) return;
      setState(() {
        _place = place;
        if (place.governorate == null) {
          _error = t('Choose a place inside an Egyptian governorate', 'اختار مكان جوه محافظة مصرية');
        }
      });
    } catch (_) {
      if (current()) {
        setState(() => _error = t('Could not get the address name. Choose the place again.', 'معرفناش نجيب اسم العنوان. اختار المكان تاني.'));
      }
    }
  }

  Future<void> _useMyLocation() async {
    setState(() { _busy = true; _error = null; });
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) throw Exception();
      final position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(timeLimit: Duration(seconds: 20)));
      await _pick(LatLng(position.latitude, position.longitude));
    } catch (_) {
      if (mounted) {
        setState(() => _error = t('We could not get your location. Allow it, or choose on the map.', 'ما قدرناش نحدد موقعك. اسمح بالوصول للموقع، أو اختار من الخريطة.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _analyze() => _run(() async {
        setState(() => _ai = null);
        final result = await apiWithPhoto('/ai/analyze-image', _photo!, fields: {
          'latitude': '${_place!.point.latitude}',
          'longitude': '${_place!.point.longitude}',
          'placeNote': [_landmark.text, _title.text, _description.text].where((text) => text.trim().isNotEmpty).join(' - '),
        });
        if (mounted) setState(() => _ai = result);
      });

  Future<void> _submit() => _run(() async {
        final place = _place!;
        final landmark = _landmark.text.trim().isEmpty ? place.address : _landmark.text.trim();
        String? optional(TextEditingController field) => field.text.trim().isEmpty ? null : field.text.trim();
        final result = await apiWithPhoto('/reports', _photo!, data: {
          'issueType': _ai!['issueType'],
          'analysisId': _ai!['analysisId'],
          'latitude': place.point.latitude,
          'longitude': place.point.longitude,
          'governorateId': place.governorate!['id'],
          'district': _cut(place.district.isEmpty ? place.governorate!['nameEn'] : place.district, 100),
          'streetOrLandmark': _cut(landmark, 255),
          'title': optional(_title),
          'description': optional(_description),
        });
        if (!mounted) return;
        _result = result;
        _goTo(_Step.done);
      });

  String _cut(String text, int length) => text.length > length ? text.substring(0, length) : text;

  void _next() {
    switch (_step) {
      case _Step.details:
        _goTo(_Step.ai);
        _analyze();
      case _Step.review:
        _submit();
      default:
        _goTo(_Step.values[_step.index + 1]);
    }
  }

  bool get _canContinue => switch (_step) {
        _Step.photo => _photo != null,
        _Step.details => _place?.governorate != null,
        _Step.ai => _ai?['issueType'] != null,
        _Step.duplicates => true,
        _Step.review => _agreed,
        _Step.done => false,
      };

  @override
  Widget build(BuildContext context) => ListView(
        controller: _scroll,
        padding: const EdgeInsets.all(16),
        children: [
          _Progress(_step),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                ...switch (_step) {
                  _Step.photo => _photoStep(),
                  _Step.details => _detailsStep(),
                  _Step.ai => _aiStep(),
                  _Step.duplicates => _duplicatesStep(),
                  _Step.review => _reviewStep(),
                  _Step.done => _doneStep(),
                },
                if (_error != null && _step != _Step.details) Notice(_error!),
                if (_step != _Step.done) ...[
                  const Divider(),
                  Row(
                    spacing: 12,
                    children: [
                      if (_step != _Step.photo)
                        OutlinedButton(onPressed: _busy ? null : () => _goTo(_Step.values[_step.index - 1]), child: Text(t('Back', 'رجوع'))),
                      Expanded(
                        child: FilledButton(
                          onPressed: _canContinue && !_busy ? _next : null,
                          child: Text(_step != _Step.review
                              ? t('Next', 'التالي')
                              : _busy
                                  ? t('Submitting…', 'جاري الإرسال…')
                                  : t('Submit report', 'إرسال البلاغ')),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      );

  Widget _photoView({double height = 260}) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.memory(_photo!, height: height, fit: BoxFit.contain),
      );

  List<Widget> _photoStep() => [
        CardTitle(t('Add a photo of the problem', 'ضيف صورة للمشكلة')),
        if (_photo != null) _photoView(),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _choosePhoto(ImageSource.camera),
          icon: const Icon(Icons.photo_camera_outlined),
          label: Text(t('Take a photo', 'صوّر دلوقتي')),
        ),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _choosePhoto(ImageSource.gallery),
          icon: const Icon(Icons.photo_library_outlined),
          label: Text(_photo == null ? t('Choose a photo', 'اختار صورة') : t('Replace', 'تغيير')),
        ),
        if (_photo != null) TextButton(onPressed: () => setState(() => _photo = null), child: Text(t('Remove', 'مسح'))),
      ];

  List<Widget> _detailsStep() => [
        CardTitle(t('Tell us about the problem', 'احكيلنا عن المشكلة')),
        OutlinedButton.icon(
          onPressed: _busy ? null : _useMyLocation,
          icon: const Icon(Icons.my_location),
          label: Text(t('Use my current location', 'استخدم موقعي الحالي')),
        ),
        Text(t('Or tap the map to place a pin', 'أو دوس على الخريطة')),
        LocationPicker(position: _place?.point, governorates: _governorates, onPick: _pick),
        // Under the map, so it can be seen without scrolling.
        if (_error != null) Notice(_error!),
        if (_place != null) Text(_place!.address, style: TextStyle(color: Palette.of(context).link)),
        if (_place?.governorate != null)
          Text('${t('Governorate', 'المحافظة')}: ${governorateName(_place!.governorate)}', style: appText(fontWeight: FontWeight.w600)),
        TextField(
          controller: _landmark,
          maxLength: 255,
          decoration: InputDecoration(
            counterText: '',
            labelText: t('Landmark (optional)', 'علامة مميزة (اختياري)'),
            hintText: t('For example: in front of a hospital', 'مثلًا: قدام مستشفى'),
          ),
        ),
        TextField(
          controller: _title,
          maxLength: 150,
          decoration: InputDecoration(counterText: '', labelText: t('Title (optional)', 'العنوان (اختياري)')),
        ),
        TextField(
          controller: _description,
          maxLength: 500,
          maxLines: 4,
          decoration: InputDecoration(alignLabelWithHint: true, labelText: t('Description (optional)', 'الوصف (اختياري)')),
        ),
      ];

  List<Widget> _aiStep() {
    final ai = _ai;
    return [
      Row(
        children: [
          Expanded(child: CardTitle(t('AI check', 'فحص AI'))),
          Pill('AI · ${_busy ? t('Analyzing', 'جاري التحليل') : 'YOLOv8'}', brand),
        ],
      ),
      _photoView(),
      if (_busy) ...[
        const LinearProgressIndicator(),
        Text(t('Analyzing your photo…', 'جاري تحليل الصورة…'), style: TextStyle(color: Palette.of(context).muted)),
      ],
      if (ai != null) ...[
        InfoItem(t('Detected class', 'الفئة المكتشفة'), detectedLabel(ai['detectedClass'])),
        InfoItem(t('Mapped category', 'التصنيف المقابل'), issueLabel(ai['issueType'])),
        InfoItem(t('Confidence', 'نسبة الثقة'), '${((ai['confidence'] as num) * 100).round()}%',
            hint: t('How sure the AI is about the problem type', 'مدى تأكد الذكاء الاصطناعي من نوع المشكلة')),
        InfoItem(t('Severity score', 'درجة الخطورة'), ai['severityScore'] == null ? '—' : '${formatNumber(ai['severityScore'])}/100',
            hint: t('Based on the type, its size and nearby vital places', 'حسب النوع والحجم والقرب من مكان حيوي')),
      ],
      if (!_busy && ai == null) OutlinedButton(onPressed: _analyze, child: Text(t('Try AI analysis again', 'إعادة تحليل الصورة'))),
    ];
  }

  List<Widget> _duplicatesStep() => [
        CardTitle(t('Duplicate check', 'فحص التكرار')),
        if (_ai!['duplicate'] == true)
          Notice(
            t('This looks like a confirmed duplicate. Submitting will support the existing report instead of creating another one.',
                'البلاغ ده مطابق لبلاغ موجود. إرساله هيضيف دعم للبلاغ الموجود بدل إنشاء بلاغ جديد.'),
            type: NoticeType.warning,
          )
        else if (_ai!['possibleDuplicate'] == true)
          Notice(
            t('A similar report may exist. The AI could not confirm an exact duplicate; this report can still be submitted.',
                'ممكن يكون فيه بلاغ مشابه، لكن الـ AI ما أكدش إنه مكرر. تقدر تبعت البلاغ عادي.'),
            type: NoticeType.warning,
          )
        else
          Notice(t('No matching report was found nearby.', 'ملقيناش بلاغ مطابق قريب من المكان ده.'), type: NoticeType.success),
      ];

  List<Widget> _reviewStep() => [
        CardTitle(t('Review your report', 'راجع البلاغ')),
        _photoView(height: 160),
        TextButton(onPressed: _busy ? null : () => _goTo(_Step.photo), child: Text(t('Edit photo', 'تعديل الصورة'))),
        const Divider(),
        Text(issueLabel(_ai!['issueType']), style: appText(fontWeight: FontWeight.w600)),
        Text(_place!.address),
        Text(_description.text.trim().isEmpty ? t('No description provided', 'مفيش وصف') : _description.text.trim(),
            style: TextStyle(color: Palette.of(context).muted)),
        TextButton(onPressed: _busy ? null : () => _goTo(_Step.details), child: Text(t('Edit details', 'تعديل التفاصيل'))),
        CheckboxListTile(
          value: _agreed,
          onChanged: (value) => setState(() => _agreed = value!),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          title: Text(t('I confirm this report is genuine', 'أؤكد إن البلاغ حقيقي')),
        ),
      ];

  List<Widget> _doneStep() {
    final duplicate = _result!['duplicate'] == true;
    final supported = _result!['supportAdded'] == true;
    final (title, text) = supported
        ? (t('Support added', 'تم إضافة دعمك'), t('This problem was already reported, so we added your support to it.', 'المشكلة دي متبلغ عنها قبل كده، فضفنا دعمك للبلاغ الموجود.'))
        : duplicate
            ? (t('Already reported', 'بلّغت عنها قبل كده'), t('You already reported this problem, so no new report was created.', 'إنت بلّغت عن المشكلة دي قبل كده، فما اتعملش بلاغ جديد.'))
            : (t('Report submitted', 'تم إرسال البلاغ'), t('Under review', 'قيد المراجعة'));
    return [
      const Icon(Icons.check_circle_outline, color: Color(0xFF059669), size: 64),
      Text(title, textAlign: TextAlign.center, style: appText(fontSize: 22, fontWeight: FontWeight.w700)),
      Text(_result!['code'], textAlign: TextAlign.center, style: appText(fontWeight: FontWeight.w700)),
      Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFEA580C))),
      FilledButton(onPressed: widget.onDone, child: Text(t('Back to dashboard', 'رجوع للرئيسية'))),
    ];
  }
}

/// The six steps as a bar, with the name of the current one.
class _Progress extends StatelessWidget {
  const _Progress(this.step);

  final _Step step;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final name = switch (step) {
      _Step.photo => t('Photo', 'الصورة'),
      _Step.details => t('Details', 'التفاصيل'),
      _Step.ai => t('AI check', 'فحص AI'),
      _Step.duplicates => t('Duplicates', 'التكرار'),
      _Step.review => t('Review', 'المراجعة'),
      _Step.done => t('Done', 'تم'),
    };
    final number = step.index + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text('${t('Step $number of 6', 'خطوة $number من 6')} · $name', style: appText(fontWeight: FontWeight.w700)),
        Row(
          spacing: 6,
          children: [
            for (final other in _Step.values)
              Expanded(
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(color: other.index <= step.index ? brand : palette.border, borderRadius: BorderRadius.circular(3)),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
