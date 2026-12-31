import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/labels.dart';
import '../core/theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/reports.dart';
import '../widgets/search_page.dart';
import 'report_details.dart';

/// The citizens who live or reported in the admin's governorate.
class CitizensPage extends StatelessWidget {
  const CitizensPage({super.key});

  @override
  Widget build(BuildContext context) => SearchPage(
        load: () => apiAll('/admin/citizens'),
        hint: t('Search by name, username, mobile or email', 'ابحث بالاسم أو الموبايل أو الإيميل'),
        textOf: (c) => '${c['fullName']} ${c['username']} ${c['mobile']} ${c['email']}',
        empty: t('No citizens found', 'مفيش مواطنين'),
        itemBuilder: (context, citizen, _) => AppCard(
          onTap: () => openPage(context, () => citizen['fullName'], _CitizenDetails(citizen['username'])),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(citizen['fullName'], style: appText(fontWeight: FontWeight.w700)),
                    Text('${citizen['username']} · ${citizen['mobile']}', style: TextStyle(color: Palette.of(context).muted, fontSize: 12)),
                    Text(
                      '${governorateName(citizen['governorate'])} · ${t('Reports here', 'بلاغاته في محافظتك')}: ${citizen['totalReports']}',
                      style: TextStyle(color: Palette.of(context).muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      );
}

class _CitizenDetails extends StatelessWidget {
  const _CitizenDetails(this.username);

  final String username;

  @override
  Widget build(BuildContext context) => DataPage<Map<String, dynamic>>(
        load: () async => await api('/admin/citizens/${Uri.encodeComponent(username)}'),
        builder: (context, citizen, reload) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  InfoItem(t('Username', 'اسم المستخدم'), citizen['username']),
                  InfoItem(t('Email', 'الإيميل'), citizen['email']),
                  InfoItem(t('Mobile', 'الموبايل'), citizen['mobile']),
                  InfoItem(t('Governorate', 'المحافظة'), governorateName(citizen['governorate'])),
                  InfoItem(t('National ID', 'الرقم القومي'), citizen['nationalIdMasked'] ?? '—'),
                  InfoItem(t('Joined', 'الانضمام'), citizen['joinedAt'] == null ? '—' : formatDate(citizen['joinedAt'])),
                ],
              ),
            ),
            Pairs([
              StatCard(Icons.description_outlined, Palette.of(context).link, citizen['totalReports'], t('Total reports', 'كل البلاغات')),
              StatCard(Icons.check_circle_outline, const Color(0xFF059669), citizen['resolved'], t('Resolved', 'تم الحل')),
              StatCard(Icons.cancel_outlined, danger, citizen['rejected'], t('Rejected', 'مرفوضة')),
            ]),
            CardTitle(t('Citizen reports', 'بلاغات المواطن')),
            MoreList(
              items: citizen['reports'],
              empty: t('No reports yet', 'لسه مفيش بلاغات'),
              itemBuilder: (report) => ReportCard(
                report,
                onTap: () async {
                  await openReport(context, report['code']);
                  await reload();
                },
              ),
            ),
          ],
        ),
      );
}
