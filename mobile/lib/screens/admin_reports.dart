import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/labels.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/reports.dart';
import '../widgets/search_page.dart';
import 'report_details.dart';

/// All the reports of the governorate.
class AdminReportsPage extends StatelessWidget {
  const AdminReportsPage({super.key});

  @override
  Widget build(BuildContext context) => SearchPage(
        load: () => apiAll('/admin/reports'),
        hint: t('Search by code, citizen or location', 'ابحث بالكود أو المواطن أو المكان'),
        textOf: (report) => '${report['code']} ${report['citizenName']} ${report['streetOrLandmark']}',
        filters: [
          ListFilter(t('All categories', 'كل الأنواع'), {for (final type in issueTypes) type: issueLabel(type)}, (report) => report['issueType']),
          ListFilter(t('All statuses', 'كل الحالات'), {for (final s in statuses) s: statusLabel(s)}, (report) => report['status']),
          ListFilter(t('All priorities', 'كل الأولويات'), {for (final p in priorities) p: priorityLabel(p)}, (report) => report['priority']),
          ListFilter(t('All AI verdicts', 'كل نتائج AI'), {for (final v in verdicts) v: verdictLabel(v)}, (report) => report['aiVerdict']),
        ],
        empty: t('No reports found', 'مفيش بلاغات'),
        itemBuilder: (context, report, reload) => ReportCard(
          report,
          details: true,
          onTap: () async {
            await openReport(context, report['code']);
            await reload();
          },
        ),
      );
}

/// The finished reports, with the team and the citizen's rating.
class ResolvedPage extends StatelessWidget {
  const ResolvedPage({super.key});

  @override
  Widget build(BuildContext context) => SearchPage(
        load: () => apiAll('/admin/reports/resolved'),
        hint: t('Search by code, team or location', 'ابحث بالكود أو الفريق أو المكان'),
        textOf: (report) => '${report['code']} ${report['teamName']} ${report['streetOrLandmark']}',
        empty: t('No resolved reports yet', 'مفيش بلاغات محلولة لسه'),
        itemBuilder: (context, report, _) {
          final palette = Palette.of(context);
          final small = TextStyle(color: palette.muted, fontSize: 12);
          return AppCard(
            onTap: () => openReport(context, report['code']),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(report['code'], style: appText(color: palette.link, fontWeight: FontWeight.w700))),
                    for (var n = 1; n <= 5; n++)
                      Icon(n <= (report['stars'] ?? 0) ? Icons.star : Icons.star_border, size: 18, color: const Color(0xFFFBBF24)),
                  ],
                ),
                Text(issueLabel(report['issueType']), style: appText(fontWeight: FontWeight.w600)),
                Text(isolated(report['streetOrLandmark']), maxLines: 1, overflow: TextOverflow.ellipsis, style: small),
                Text('${report['teamName'] ?? '—'} · ${formatDate(report['resolvedAt'])}', style: small),
              ],
            ),
          );
        },
      );
}
