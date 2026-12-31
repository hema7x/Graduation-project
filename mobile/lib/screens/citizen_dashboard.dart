import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/labels.dart';
import '../core/theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import 'report_details.dart';

class CitizenDashboard extends StatelessWidget {
  const CitizenDashboard({super.key, required this.onReport, required this.onViewAll});

  final VoidCallback onReport;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) => DataPage<Map<String, dynamic>>(
        load: () async => await api('/dashboard/citizen'),
        builder: (context, data, reload) {
          Future<void> open(String code) async {
            await openReport(context, code);
            await reload();
          }

          final palette = Palette.of(context);
          final governorate = data['governorate'];
          final pending = data['pendingConfirmation'];
          final List<dynamic> recent = data['recentReports'];
          final byStatus = Map<String, int>.from(data['byStatus']);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${t('Hello', 'أهلاً')}, ${(app.user['fullName'] as String).split(' ').first}',
                      style: appText(fontSize: 24, fontWeight: FontWeight.w800)),
                  Text(t('Here is what is happening with your reports.', 'ده آخر ما حصل في بلاغاتك.'), style: TextStyle(color: palette.muted)),
                ],
              ),
              FilledButton.icon(onPressed: onReport, icon: const Icon(Icons.add), label: Text(t('Report an issue', 'بلّغ عن مشكلة'))),
              if (pending != null)
                AppCard(
                  borderColor: const Color(0xFFEA580C),
                  onTap: () => open(pending['code']),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CardTitle(t('Action needed', 'مطلوب إجراء')),
                            Text('${pending['code']} · ${t('A repair is ready for your confirmation.', 'فيه إصلاح مستني تأكيدك.')}'),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(onPressed: () => open(pending['code']), child: Text(t('Review now', 'راجع دلوقتي'))),
                    ],
                  ),
                ),
              Pairs([
                StatCard(Icons.description_outlined, palette.link, data['totalReports'], t('My reports', 'بلاغاتي')),
                StatCard(Icons.build_outlined, const Color(0xFF9333EA), data['inProgress'], t('In progress', 'قيد التنفيذ')),
                StatCard(Icons.assignment_turned_in_outlined, const Color(0xFFEA580C), data['awaitingConfirmation'], t('Awaiting my confirmation', 'في انتظار تأكيدي')),
                StatCard(Icons.check_circle_outline, const Color(0xFF059669), data['resolved'], t('Resolved', 'تم الحل')),
              ]),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: CardTitle(t('Recent reports', 'آخر البلاغات'))),
                        TextButton(onPressed: onViewAll, child: Text(t('View all', 'عرض الكل'))),
                      ],
                    ),
                    if (recent.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(t('No reports yet', 'لسه مفيش بلاغات'), textAlign: TextAlign.center, style: TextStyle(color: palette.muted)),
                      ),
                    for (final (i, report) in recent.indexed) ...[
                      if (i > 0) const Divider(),
                      InkWell(
                        onTap: () => open(report['code']),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 6,
                            children: [
                              Text(issueLabel(report['issueType']), style: appText(fontWeight: FontWeight.w600)),
                              Text('${report['code']} · ${formatDate(report['createdAt'])}', style: TextStyle(color: palette.muted, fontSize: 12)),
                              Pill.status(report['status']),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CardTitle(t('Reports by status', 'البلاغات حسب الحالة')),
                    const SizedBox(height: 16),
                    Donut([for (final entry in byStatus.entries) (statusColor(entry.key), entry.value)]),
                    const SizedBox(height: 12),
                    for (final entry in byStatus.entries) LegendRow(statusColor(entry.key), statusLabel(entry.key), entry.value),
                  ],
                ),
              ),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    CardTitle('${t('Your governorate this month', 'محافظتك الشهر ده')}: ${governorateName(app.user['governorate'])}'),
                    _GovernorateRow(Icons.note_add_outlined, governorate['newReports'], t('New reports', 'بلاغات جديدة')),
                    _GovernorateRow(Icons.build_outlined, governorate['beingFixed'], t('Being fixed', 'قيد الإصلاح')),
                    _GovernorateRow(Icons.trending_up, '${governorate['resolutionRate']}%', t('Resolution rate', 'نسبة الحل')),
                  ],
                ),
              ),
            ],
          );
        },
      );
}

class _GovernorateRow extends StatelessWidget {
  const _GovernorateRow(this.icon, this.value, this.label);

  final IconData icon;
  final Object value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: palette.soft, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Icon(icon, color: palette.link, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: TextStyle(color: palette.muted))),
          Text('$value', style: appText(fontSize: 18, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
