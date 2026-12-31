import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/labels.dart';
import '../widgets/reports.dart';
import '../widgets/search_page.dart';
import 'report_details.dart';

class MyReportsPage extends StatelessWidget {
  const MyReportsPage({super.key});

  @override
  Widget build(BuildContext context) => SearchPage(
        load: () => apiAll('/reports/mine'),
        hint: t('Search by code or place', 'ابحث بالكود أو المكان'),
        textOf: (report) => '${report['code']} ${report['streetOrLandmark']} ${report['district']}',
        filters: [
          ListFilter(t('All statuses', 'كل الحالات'), {for (final s in statuses) s: statusLabel(s)}, (report) => report['status']),
          ListFilter(t('All categories', 'كل الأنواع'), {for (final type in issueTypes) type: issueLabel(type)}, (report) => report['issueType']),
        ],
        empty: t('No reports found', 'مفيش بلاغات'),
        itemBuilder: (context, report, reload) => ReportCard(
          report,
          onTap: () async {
            await openReport(context, report['code']);
            await reload();
          },
        ),
      );
}
