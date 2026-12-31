import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/labels.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/reports.dart';
import 'report_actions.dart';

const _reached = {
  'UNDER_REVIEW': 2,
  'RETURNED_TO_ADMIN': 2,
  'ASSIGNED': 3,
  'IN_PROGRESS': 4,
  'PENDING_VERIFICATION': 5,
  'AWAITING_CONFIRMATION': 6,
  'RESOLVED': 7,
};

/// Opens a report. The page under it should load again after this.
Future<void> openReport(BuildContext context, String code) => openPage(context, () => code, ReportDetails(code: code));

/// When the report last got this status. A report can be assigned or returned more than once.
Map<String, dynamic>? latestEntry(Map<String, dynamic> report, String status) =>
    (report['timeline'] as List<dynamic>).lastWhere((entry) => entry['status'] == status, orElse: () => null);

/// A report, with what the signed-in user can do about it.
class ReportDetails extends StatelessWidget {
  const ReportDetails({super.key, required this.code});

  final String code;

  @override
  Widget build(BuildContext context) => DataPage<Map<String, dynamic>>(
        load: () async => await api('/reports/$code'),
        builder: (_, report, reload) => Builder(
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              _header(report),
              ?_action(report, () => _reloadFromTop(context, reload)),
              if (_showsRepair(report)) _submittedRepair(report),
              _summary(context, report),
              _Timeline(report),
            ],
          ),
        ),
      );

  /// The new status is at the top of the page.
  Future<void> _reloadFromTop(BuildContext context, Future<void> Function() reload) async {
    await reload();
    if (context.mounted) Scrollable.maybeOf(context)?.position.jumpTo(0);
  }

  Widget? _action(Map<String, dynamic> report, Future<void> Function() reload) => switch ((app.role, report['status'])) {
        ('CITIZEN', 'AWAITING_CONFIRMATION') => _ConfirmRepair(report, reload),
        ('MAINTENANCE', 'ASSIGNED') => AcceptTask(report, reload),
        ('MAINTENANCE', 'IN_PROGRESS') => LogWork(report, reload),
        ('ADMIN' || 'WORKER', 'UNDER_REVIEW' || 'RETURNED_TO_ADMIN') => ReviewReport(report, reload),
        ('ADMIN' || 'WORKER', 'PENDING_VERIFICATION') => VerifyRepair(report, reload),
        _ => null,
      };

  /// While a repair waits for verification, the admin sees it in the verification section instead.
  bool _showsRepair(Map<String, dynamic> report) =>
      report['resolution'] != null &&
      app.role != 'CITIZEN' &&
      (['AWAITING_CONFIRMATION', 'RESOLVED'].contains(report['status']) || (app.role == 'MAINTENANCE' && report['status'] == 'PENDING_VERIFICATION'));

  Widget _submittedRepair(Map<String, dynamic> report) => AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            CardTitle(t('Submitted repair', 'الإصلاح اللي اتبعت')),
            submittedComparison(report),
            Text('${t('Team note', 'ملاحظة الفريق')}: ${report['resolution']['note'] ?? '—'}'),
          ],
        ),
      );

  Widget _header(Map<String, dynamic> report) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Text(issueLabel(report['issueType']), style: appText(fontSize: 22, fontWeight: FontWeight.w800)),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [Pill(_priority(report), priorityColor(report['priority'])), Pill.status(report['status'])],
          ),
        ],
      );

  String _priority(Map<String, dynamic> report) {
    final label = priorityLabel(report['priority']);
    return report['priorityScore'] == null ? label : '$label · ${formatNumber(report['priorityScore'])}/100';
  }

  Widget _summary(BuildContext context, Map<String, dynamic> report) {
    final palette = Palette.of(context);
    final ai = report['aiAssessment'];
    final maintenance = app.role == 'MAINTENANCE';
    final adminNote = latestEntry(report, 'ASSIGNED')?['note'] ?? '';
    final String description = report['description'] ?? '';
    final point = '${(report['latitude'] as num).toStringAsFixed(5)}, ${(report['longitude'] as num).toStringAsFixed(5)}';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          CardTitle(maintenance ? t('Task details', 'تفاصيل المهمة') : t('Summary', 'الملخص')),
          ReportPhoto(report['photoUrl'], height: 240),
          Text(description.isEmpty ? t('No description provided', 'مفيش وصف') : description),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: palette.soft, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                Icon(Icons.place_outlined, color: palette.link),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(isolated(report['streetOrLandmark']), style: appText(fontWeight: FontWeight.w600)),
                      Text(point, textDirection: TextDirection.ltr, style: TextStyle(color: palette.muted, fontSize: 12)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: t('Copy address', 'نسخ العنوان'),
                  icon: const Icon(Icons.copy, size: 18),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: report['streetOrLandmark']));
                    if (context.mounted) showMessage(context, t('Address copied', 'تم نسخ العنوان'));
                  },
                ),
              ],
            ),
          ),
          if (maintenance) ...[
            if (adminNote.isNotEmpty) Notice('${t('Admin note', 'ملاحظة الأدمن')}: $adminNote', type: NoticeType.info),
          ] else ...[
            InfoItem(t('Citizen', 'المواطن'), report['citizenName'] ?? '—'),
            InfoItem(t('Category', 'النوع'), issueLabel(report['issueType'])),
            InfoItem(t('Priority', 'الأولوية'), _priority(report)),
            InfoItem(t('Confidence', 'نسبة الثقة'), ai?['confidence'] == null ? '—' : '${formatNumber(ai['confidence'] * 100)}%'),
            InfoItem(t('Severity score', 'درجة الخطورة'), ai?['severityScore'] == null ? '—' : '${formatNumber(ai['severityScore'])}/100'),
            InfoItem(t('Team', 'الفريق'), report['team']?['name'] ?? '—'),
            InfoItem(t('Date', 'التاريخ'), formatDateTime(report['createdAt'])),
          ],
        ],
      ),
    );
  }
}

/// The photos before and after the repair, and the citizen's answer.
class _ConfirmRepair extends StatelessWidget {
  const _ConfirmRepair(this.report, this.reload);

  final Map<String, dynamic> report;
  final Future<void> Function() reload;

  Future<void> _answer(BuildContext context, bool confirmed) async {
    final sent = await showDialog<bool>(context: context, builder: (_) => _ConfirmDialog(report, confirmed));
    if (sent != true) return;
    if (context.mounted) showMessage(context, t('Thank you', 'شكراً'));
    await reload();
  }

  @override
  Widget build(BuildContext context) => AppCard(
        borderColor: const Color(0xFFEA580C),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            CardTitle(t('Is the problem fixed?', 'هل المشكلة اتصلحت؟')),
            Text(t('Compare the photos and confirm the problem is fixed.', 'قارن الصور وأكد إن المشكلة اتصلحت.')),
            BeforeAfter(before: ReportPhoto(report['photoUrl']), after: ReportPhoto(report['resolution']?['afterPhotoUrl'])),
            Text('${t('Team note', 'ملاحظة الفريق')}: ${report['resolution']?['note'] ?? '—'}'),
            FilledButton(onPressed: () => _answer(context, true), child: Text(t('Confirm resolution', 'تأكيد الإصلاح'))),
            OutlinedButton(onPressed: () => _answer(context, false), child: Text(t('Report unresolved', 'الإبلاغ عن عدم الحل'))),
          ],
        ),
      );
}

class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog(this.report, this.confirmed);

  final Map<String, dynamic> report;
  final bool confirmed;

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  final _comment = TextEditingController();
  int _stars = 0;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() { _busy = true; _error = null; });
    try {
      await api('/reports/${widget.report['id']}/confirmation', method: 'POST', body: {
        'confirmed': widget.confirmed,
        if (widget.confirmed) 'stars': _stars,
        'comment': _comment.text.trim(),
      });
      if (mounted) Navigator.pop(context, true);
    } on ApiError catch (error) {
      if (mounted) setState(() { _busy = false; _error = error.message; });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(widget.confirmed ? t('Confirm resolution', 'تأكيد الإصلاح') : t('Report unresolved', 'الإبلاغ عن عدم الحل')),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            if (widget.confirmed) ...[
              Text('${t('How was the work of', 'إيه رأيك في شغل')} ${widget.report['team']?['name'] ?? t('the team', 'الفريق')}${t('?', '؟')}'),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var n = 1; n <= 5; n++)
                    IconButton(
                      tooltip: '$n',
                      padding: EdgeInsets.zero,
                      onPressed: () => setState(() => _stars = n),
                      icon: Icon(n <= _stars ? Icons.star : Icons.star_border, color: const Color(0xFFFBBF24), size: 32),
                    ),
                ],
              ),
            ],
            TextField(
              controller: _comment,
              maxLines: 3,
              maxLength: 500,
              decoration: InputDecoration(alignLabelWithHint: true, labelText: t('Comment (optional)', 'تعليق (اختياري)')),
            ),
            if (_error != null) Notice(_error!),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(t('Cancel', 'إلغاء'))),
          FilledButton(
            onPressed: _busy || (widget.confirmed && _stars == 0) ? null : _submit,
            child: Text(t('Submit', 'إرسال')),
          ),
        ],
      );
}

class _Timeline extends StatelessWidget {
  const _Timeline(this.report);

  final Map<String, dynamic> report;

  String? _when(String status) => latestEntry(report, status)?['changedAt'];

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final done = _reached[report['status']] ?? 2;
    final stages = [
      (t('Received', 'تم الاستلام'), report['createdAt']),
      (t('AI checked', 'فحص AI'), report['createdAt']),
      (t('Under review', 'قيد المراجعة'), report['createdAt']),
      (t('Assigned', 'تم التعيين'), _when('ASSIGNED')),
      (t('In progress', 'قيد التنفيذ'), _when('IN_PROGRESS')),
      (t('Pending verification', 'في انتظار التحقق'), report['resolution']?['submittedAt']),
      (app.role == 'CITIZEN' ? t('Ready for your review', 'جاهز لمراجعتك') : t('Verified, awaiting citizen confirmation', 'تم التحقق، في انتظار تأكيد المواطن'), _when('AWAITING_CONFIRMATION')),
      (t('Resolved', 'تم الحل'), _when('RESOLVED')),
    ];
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          CardTitle(t('Timeline', 'المسار')),
          for (final (i, (label, date)) in stages.indexed)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(i <= done ? Icons.check_circle : Icons.radio_button_unchecked, color: i <= done ? palette.link : palette.border),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: appText(fontWeight: FontWeight.w600, color: i <= done ? null : palette.muted)),
                      if (i <= done && date != null) Text(formatDateTime(date), style: TextStyle(color: palette.muted, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          if (report['status'] == 'REJECTED')
            Row(
              children: [
                const Icon(Icons.cancel, color: danger),
                const SizedBox(width: 12),
                Expanded(child: Text(statusLabel('REJECTED'), style: appText(fontWeight: FontWeight.w600))),
              ],
            ),
        ],
      ),
    );
  }
}
