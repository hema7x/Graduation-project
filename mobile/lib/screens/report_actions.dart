import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/labels.dart';
import '../core/photo.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/reports.dart';
import 'report_details.dart';

/// What the team submitted, with the AI's opinion that was saved with it.
Widget submittedComparison(Map<String, dynamic> report, {String? hint}) => RepairComparison(
      before: ReportPhoto(report['photoUrl']),
      after: ReportPhoto(report['resolution']['afterPhotoUrl']),
      decision: report['resolution']['aiDecision'],
      score: report['resolution']['aiRepairScore'],
      hint: hint,
    );

/// A step that the staff can take on a report.
abstract class ReportAction extends StatefulWidget {
  const ReportAction(this.report, this.reload, {super.key});

  final Map<String, dynamic> report;
  final Future<void> Function() reload;
}

abstract class _ReportActionState<T extends ReportAction> extends State<T> with Requests<T> {
  int get id => widget.report['id'];

  Future<void> submit(Future<void> Function() request, String message) async {
    await run(() async {
      try {
        await request();
      } on ApiError catch (e) {
        if (e.status != 409) rethrow;
        // Someone else changed the report first: show where it stands now.
        message = e.message;
      }
      if (mounted) showMessage(context, message);
      await widget.reload();
    });
  }

  Widget section(String? title, Color color, List<Widget> children) => AppCard(
        borderColor: color,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            if (title != null) CardTitle(title),
            ...children,
            if (error != null) Notice(error!),
          ],
        ),
      );
}

class AcceptTask extends ReportAction {
  const AcceptTask(super.report, super.reload, {super.key});

  @override
  State<AcceptTask> createState() => _AcceptTaskState();
}

class _AcceptTaskState extends _ReportActionState<AcceptTask> {
  @override
  Widget build(BuildContext context) => section(null, const Color(0xFF2563EB), [
        FilledButton(
          onPressed: busy
              ? null
              : () => submit(() => api('/maintenance/tasks/$id/start', method: 'POST'), t('Assignment accepted', 'تم قبول المهمة')),
          child: Text(t('Accept assignment', 'قبول المهمة')),
        ),
      ]);
}

/// The team's result: a photo of the repair, or why it could not be done.
class LogWork extends ReportAction {
  const LogWork(super.report, super.reload, {super.key});

  @override
  State<LogWork> createState() => _LogWorkState();
}

class _LogWorkState extends _ReportActionState<LogWork> {
  final _note = TextEditingController();
  final _reason = TextEditingController();
  String? _fixed;
  Uint8List? _photo;
  // The AI's opinion on the photo. Null while it is comparing, and empty when it could not.
  Map<String, dynamic>? _check;

  @override
  void dispose() {
    _note.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _choosePhoto(ImageSource source) async {
    setState(() => error = null);
    final Uint8List? photo;
    try {
      photo = await pickPhoto(source);
    } on PhotoError catch (e) {
      if (mounted) setState(() => error = e.message);
      return;
    }
    if (photo == null || !mounted) return;
    setState(() { _photo = photo; _check = null; });
    Map<String, dynamic> check;
    try {
      check = await apiWithPhoto('/maintenance/tasks/$id/repair-check', photo);
    } on ApiError {
      check = {};
    }
    // The photo may have been replaced while the AI was comparing.
    if (mounted && photo == _photo) setState(() => _check = check);
  }

  void _send(bool fixed) {
    final text = (fixed ? _note : _reason).text.trim();
    final missing = fixed && _photo == null
        ? t('Please add an after photo', 'ضيف صورة بعد الإصلاح')
        : text.isNotEmpty
            ? null
            : fixed
                ? t('Please add a work note', 'اكتب ملاحظة الشغل')
                : t('Please write why it could not be fixed', 'اكتب سبب عدم الإصلاح');
    if (missing != null) return setState(() => error = missing);
    submit(
      () => apiWithPhoto('/maintenance/tasks/$id/resolution', fixed ? _photo : null, data: {'fixed': fixed, 'note': text}),
      fixed ? t('Submitted for verification', 'تم الإرسال للتحقق') : t('Returned to admin', 'تم إرجاع البلاغ للأدمن'),
    );
  }

  @override
  Widget build(BuildContext context) => section(t('Log work', 'تسجيل الشغل'), const Color(0xFF9333EA), [
        Text(t('Is it fixed?', 'هل اتصلحت؟')),
        ChoiceTabs(
          options: {'yes': t('Yes', 'أيوه'), 'no': t('No', 'لأ')},
          value: _fixed,
          onChanged: (value) => setState(() { _fixed = value; error = null; }),
        ),
        if (_fixed == 'yes') ..._fixedFields(),
        if (_fixed == 'no') ...[
          Notice(
            t('Return the task only if your team cannot fix it. If the work is not finished yet, leave the task in progress.',
                'رجّع المهمة بس لو فريقك مش هيقدر يصلحها. لو الشغل لسه ما خلصش، سيبها قيد التنفيذ.'),
            type: NoticeType.info,
          ),
          FieldLabel(t('Why could it not be fixed?', 'ليه ما اتصلحتش؟'), required: true),
          TextField(controller: _reason, maxLines: 3, maxLength: 255),
          FilledButton(onPressed: busy ? null : () => _send(false), child: Text(t('Return to admin', 'إرجاع للأدمن'))),
        ],
      ]);

  List<Widget> _fixedFields() => [
        FieldLabel(t('A photo of the place after the repair', 'صورة للمكان بعد الإصلاح'), required: true),
        Row(
          spacing: 10,
          children: [
            for (final (source, icon, label) in [
              (ImageSource.camera, Icons.photo_camera_outlined, t('Camera', 'الكاميرا')),
              (ImageSource.gallery, Icons.photo_library_outlined, t('Gallery', 'الصور')),
            ])
              Expanded(child: OutlinedButton.icon(onPressed: busy ? null : () => _choosePhoto(source), icon: Icon(icon), label: Text(label))),
          ],
        ),
        if (_photo != null)
          RepairComparison(
            before: ReportPhoto(widget.report['photoUrl']),
            after: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(_photo!, fit: BoxFit.cover)),
            checking: _check == null,
            decision: _check?['aiDecision'],
            score: _check?['aiRepairScore'],
            hint: t('This is a suggestion. You can still submit, and the admin will see it too.', 'ده رأي مساعد. تقدر تبعت عادي، والأدمن هيشوفه كمان.'),
          ),
        FieldLabel(t('Work note', 'ملاحظة الشغل'), required: true),
        TextField(controller: _note, maxLines: 4, maxLength: 2000),
        FilledButton(onPressed: busy ? null : () => _send(true), child: Text(t('Submit for verification', 'إرسال للتحقق'))),
      ];
}

/// The admin assigns a new or returned report to a team, or rejects it.
class ReviewReport extends ReportAction {
  const ReviewReport(super.report, super.reload, {super.key});

  @override
  State<ReviewReport> createState() => _ReviewReportState();
}

class _ReviewReportState extends _ReportActionState<ReviewReport> {
  final _note = TextEditingController();
  List<dynamic>? _teams;
  int? _teamId;
  late String _priority = widget.report['priority'];
  bool _valid = true;

  @override
  void initState() {
    super.initState();
    _loadTeams();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _loadTeams() async {
    await run(() async {
      final List<dynamic> all = await api('/admin/teams');
      final teams = all.where((team) => team['memberRole'] == 'MAINTENANCE').toList();
      // A team of the report's type, preferably one that has members.
      final matching = teams.where((team) => team['issueType'] == widget.report['issueType']);
      final suggested = matching.where((team) => team['membersCount'] > 0).firstOrNull ?? matching.firstOrNull;
      if (mounted) setState(() { _teams = teams; _teamId = suggested?['id']; });
    });
  }

  void _submit() {
    if (_valid && _teamId == null) return setState(() => error = t('Choose a team', 'اختار فريق'));
    submit(
      () => api('/admin/reports/$id/review', method: 'POST', body: {
        'valid': _valid,
        if (_valid) 'priority': _priority,
        if (_valid) 'teamId': _teamId,
        'note': _note.text.trim(),
      }),
      _valid ? t('Assigned to team', 'تم التعيين للفريق') : t('Report rejected', 'تم رفض البلاغ'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final returned = widget.report['status'] == 'RETURNED_TO_ADMIN' ? latestEntry(widget.report, 'RETURNED_TO_ADMIN') : null;
    return section(t('Review decision', 'قرار المراجعة'), brand, [
      if (returned?['note'] != null)
        Notice('${t('Why it was returned', 'سبب الإرجاع')}: ${returned!['note']}\n${returned['changedByName'] ?? ''}'.trim(), type: NoticeType.warning),
      ChoiceTabs(
        options: {'yes': t('Valid', 'صالح'), 'no': t('Not valid', 'غير صالح')},
        value: _valid ? 'yes' : 'no',
        onChanged: (value) => setState(() { _valid = value == 'yes'; error = null; }),
      ),
      if (_valid) ..._assignment(),
      TextField(
        controller: _note,
        maxLines: 3,
        maxLength: 255,
        decoration: InputDecoration(alignLabelWithHint: true, labelText: t('Note (optional)', 'ملاحظة (اختياري)')),
      ),
      if (_teams == null && !busy)
        OutlinedButton(onPressed: _loadTeams, child: Text(t('Load the teams again', 'حمّل الفرق تاني'))),
      FilledButton(
        style: _valid ? null : FilledButton.styleFrom(backgroundColor: danger),
        onPressed: busy || (_valid && _teams == null) ? null : _submit,
        child: Text(_valid ? t('Assign to team', 'تعيين لفريق') : t('Reject report', 'رفض البلاغ')),
      ),
    ]);
  }

  List<Widget> _assignment() {
    final teams = _teams ?? const [];
    final team = teams.where((team) => team['id'] == _teamId).firstOrNull;
    return [
      FieldLabel(t('Priority', 'الأولوية')),
      DropdownButtonFormField<String>(
        initialValue: _priority,
        items: [for (final p in priorities) DropdownMenuItem(value: p, child: Text(priorityLabel(p)))],
        onChanged: (value) => _priority = value!,
      ),
      FieldLabel(t('Team', 'الفريق')),
      DropdownButtonFormField<int>(
        // The suggested team is applied when the list arrives.
        key: ValueKey(teams.length),
        initialValue: _teamId,
        isExpanded: true,
        hint: Text(t('Choose a team', 'اختار فريق')),
        items: [
          for (final team in teams)
            DropdownMenuItem(
              value: team['id'] as int,
              child: Text('${team['name']} · ${t('${team['membersCount']} members', 'عدد الأفراد ${team['membersCount']}')}', overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (value) => setState(() => _teamId = value),
      ),
      Text(t('Only the members of this team will get the report.', 'البلاغ هيوصل لأفراد الفريق ده بس.'), style: TextStyle(color: Palette.of(context).muted, fontSize: 12)),
      if (team != null && team['membersCount'] == 0)
        Notice(
          t('This team has no members, so nobody will get the report. Add members to it first.', 'الفريق ده مفيهوش أفراد، فالبلاغ مش هيوصل لحد. ضيف له أفراد الأول.'),
          type: NoticeType.warning,
        ),
      if (team != null && team['issueType'] != widget.report['issueType'])
        Notice(t('This team handles a different type of problem.', 'الفريق ده متخصص في نوع مشاكل تاني.'), type: NoticeType.warning),
    ];
  }
}

/// The admin accepts a submitted repair, or sends it back to the team.
class VerifyRepair extends ReportAction {
  const VerifyRepair(super.report, super.reload, {super.key});

  @override
  State<VerifyRepair> createState() => _VerifyRepairState();
}

class _VerifyRepairState extends _ReportActionState<VerifyRepair> {
  void _answer(bool approved) => submit(
        () => api('/admin/reports/$id/verify-repair', method: 'POST', body: {'approved': approved, 'note': ''}),
        approved ? t('Citizen notified', 'تم إخطار المواطن') : t('Returned to team', 'تمت الإعادة للفريق'),
      );

  @override
  Widget build(BuildContext context) => section(t('Verify the repair', 'تحقق من الإصلاح'), brand, [
        submittedComparison(widget.report, hint: t('This is a suggestion. The decision is yours.', 'ده رأي مساعد، والقرار ليك.')),
        Text('${t('Team note', 'ملاحظة الفريق')}: ${widget.report['resolution']['note'] ?? '—'}'),
        FilledButton(onPressed: busy ? null : () => _answer(true), child: Text(t('Accept and notify citizen', 'قبول وإخطار المواطن'))),
        OutlinedButton(onPressed: busy ? null : () => _answer(false), child: Text(t('Return to team', 'إعادة للفريق'))),
      ]);
}
