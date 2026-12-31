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

// The whole team shares the tasks, so what a teammate finishes shows up by itself.
const _refreshEvery = Duration(seconds: 10);

Widget _taskCard(BuildContext context, dynamic task, Future<void> Function() reload) => ReportCard(
      task,
      onTap: () async {
        await openReport(context, task['code']);
        await reload();
      },
    );

class MaintenanceDashboard extends StatelessWidget {
  const MaintenanceDashboard({super.key});

  @override
  Widget build(BuildContext context) => DataPage<Map<String, dynamic>>(
        load: () async => await api('/dashboard/maintenance'),
        refreshEvery: _refreshEvery,
        builder: (context, data, reload) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(gradient: const LinearGradient(colors: [navy, brand]), borderRadius: BorderRadius.circular(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('Your team', 'فريقك'), style: const TextStyle(color: Colors.white70)),
                  Text(data['teamName'], style: appText(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                  Text('${t('Hello', 'أهلاً')}, ${(app.user['fullName'] as String).split(' ').first}', style: const TextStyle(color: Colors.white70)),
                ],
              ),
            ),
            Pairs([
              StatCard(Icons.assignment_outlined, const Color(0xFF2563EB), data['newTasks'], t('New', 'جديدة')),
              StatCard(Icons.build_outlined, const Color(0xFF9333EA), data['inProgress'], t('In progress', 'قيد التنفيذ')),
              StatCard(Icons.schedule, const Color(0xFF0891B2), data['awaitingVerification'], t('Awaiting verification', 'في انتظار المراجعة')),
              StatCard(Icons.check_circle_outline, const Color(0xFF059669), data['completed'], t('Completed', 'مكتملة')),
              StatCard(Icons.star_outline, const Color(0xFFEA580C), data['myRating'] == null ? '—' : formatNumber(data['myRating']), t('Team rating', 'تقييم الفريق')),
            ]),
            CardTitle(t("Today's tasks", 'مهام النهارده')),
            MoreList(
              items: data['todayTasks'],
              empty: t('No tasks here', 'مفيش مهام هنا'),
              itemBuilder: (task) => _taskCard(context, task, reload),
            ),
          ],
        ),
      );
}

class TasksPage extends StatefulWidget {
  const TasksPage({super.key});

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  String _tab = 'new';

  @override
  Widget build(BuildContext context) {
    final tabs = {
      'new': (t('New', 'جديدة'), ['ASSIGNED']),
      'progress': (t('In progress', 'قيد التنفيذ'), ['IN_PROGRESS']),
      'waiting': (t('Awaiting verification', 'في انتظار المراجعة'), ['PENDING_VERIFICATION', 'AWAITING_CONFIRMATION']),
      'done': (t('Completed', 'مكتملة'), ['RESOLVED']),
    };
    return DataPage<List<dynamic>>(
      load: () async => await api('/maintenance/tasks'),
      refreshEvery: _refreshEvery,
      builder: (context, tasks, reload) {
        List<dynamic> of(String tab) => tasks.where((task) => tabs[tab]!.$2.contains(task['status'])).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            ChoicePills(
              options: {for (final MapEntry(:key, :value) in tabs.entries) key: '${value.$1} (${of(key).length})'},
              value: _tab,
              onChanged: (tab) => setState(() => _tab = tab),
            ),
            MoreList(
              key: ValueKey(_tab),
              items: of(_tab),
              empty: t('No tasks here', 'مفيش مهام هنا'),
              itemBuilder: (task) => _taskCard(context, task, reload),
            ),
          ],
        );
      },
    );
  }
}
