import 'dart:math';

import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/labels.dart';
import '../core/theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import 'report_details.dart';

/// The first page of an admin and of a worker.
class AdminDashboard extends StatelessWidget {
  const AdminDashboard({super.key});

  @override
  Widget build(BuildContext context) => DataPage<(Map<String, dynamic>, List<dynamic>)>(
        load: () async => (await api('/dashboard/admin') as Map<String, dynamic>, await api('/admin/teams') as List<dynamic>),
        builder: (context, page, reload) {
          final (data, teams) = page;
          final palette = Palette.of(context);
          final byCategory = Map<String, int>.from(data['byCategory']);
          final byStatus = Map<String, int>.from(data['byStatus']);
          final List<dynamic> top = data['topPriority'];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Text(governorateName(app.user['governorate']), style: appText(fontSize: 24, fontWeight: FontWeight.w800)),
              Pairs([
                StatCard(Icons.assignment_outlined, palette.link, data['openReports'], t('Open reports', 'بلاغات مفتوحة')),
                StatCard(Icons.schedule, const Color(0xFFEA580C), data['underReview'], t('Under review', 'قيد المراجعة')),
                StatCard(Icons.build_outlined, const Color(0xFF9333EA), data['inProgress'], t('In progress', 'قيد التنفيذ')),
                StatCard(Icons.fact_check_outlined, const Color(0xFF0891B2), data['pendingVerification'], t('Pending verification', 'في انتظار التحقق')),
                StatCard(Icons.check_circle_outline, const Color(0xFF059669), data['resolved'], t('Resolved', 'تم الحل')),
                StatCard(Icons.gpp_maybe_outlined, danger, data['fakeOrFlagged'], t('Fake or flagged', 'مزيف أو مُبلّغ عنه')),
              ]),
              _card(t('Reports over time (last 7 days)', 'البلاغات عبر الوقت (آخر 7 أيام)'), [_LineChart(data['last7Days'])]),
              _card(t('Reports by category', 'البلاغات حسب النوع'), [
                Donut([for (final entry in byCategory.entries) (issueColor(entry.key), entry.value)]),
                const SizedBox(height: 12),
                for (final entry in byCategory.entries) LegendRow(issueColor(entry.key), issueLabel(entry.key), entry.value),
              ]),
              _card(t('Reports by status', 'البلاغات حسب الحالة'), [
                for (final status in statuses) _StatusBar(status, byStatus[status] ?? 0, max(1, byStatus.values.fold(0, max))),
              ]),
              _card(t('Top 5 priority queue', 'أعلى 5 أولويات'), [
                if (top.isEmpty) Text(t('No reports yet', 'لسه مفيش بلاغات'), textAlign: TextAlign.center, style: TextStyle(color: palette.muted)),
                for (final report in top)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    onTap: () async {
                      await openReport(context, report['code']);
                      await reload();
                    },
                    leading: SizedBox(
                      width: 42,
                      child: Text(report['priorityScore'] == null ? '—' : formatNumber(report['priorityScore']), style: appText(fontSize: 18, fontWeight: FontWeight.w700)),
                    ),
                    title: Text('${report['code']} · ${issueLabel(report['issueType'])}', style: appText(fontSize: 14, fontWeight: FontWeight.w600)),
                    subtitle: Text(isolated(report['streetOrLandmark']), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: palette.muted, fontSize: 12)),
                    trailing: Pill(priorityLabel(report['priority']), priorityColor(report['priority'])),
                  ),
              ]),
              _card(t('Team performance', 'أداء الفرق'), [
                if (teams.isEmpty) Text(t('No teams yet', 'لسه مفيش فرق'), textAlign: TextAlign.center, style: TextStyle(color: palette.muted)),
                for (final team in teams)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(issueIcon(team['issueType']), color: issueColor(team['issueType'])),
                    title: Text(team['name'], style: appText(fontSize: 14, fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      '${t('Members', 'الأعضاء')}: ${team['membersCount']} · ${t('Active tasks', 'مهام نشطة')}: ${team['activeTasks']}',
                      style: TextStyle(color: palette.muted, fontSize: 12),
                    ),
                    trailing: Rating(team),
                  ),
              ]),
            ],
          );
        },
      );

  Widget _card(String title, List<Widget> children) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [CardTitle(title), const SizedBox(height: 12), ...children]),
      );
}

/// The average rating of a team, and how many citizens rated it.
class Rating extends StatelessWidget {
  const Rating(this.team, {super.key});

  final Map<String, dynamic> team;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          const Icon(Icons.star, size: 16, color: Color(0xFFFBBF24)),
          Text(team['averageRating'] == null ? '—' : (team['averageRating'] as num).toStringAsFixed(1), style: appText(fontWeight: FontWeight.w700)),
          Text('(${team['ratingsCount']})', style: TextStyle(color: Palette.of(context).muted, fontSize: 12)),
        ],
      );
}

class _StatusBar extends StatelessWidget {
  const _StatusBar(this.status, this.count, this.most);

  final String status;
  final int count;
  final int most;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          spacing: 4,
          children: [
            Row(children: [Expanded(child: Text(statusLabel(status))), Text('$count', style: appText(fontWeight: FontWeight.w700))]),
            LinearProgressIndicator(
              value: count / most,
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
              color: statusColor(status),
              backgroundColor: Palette.of(context).soft,
            ),
          ],
        ),
      );
}

/// The number of new reports on each day.
class _LineChart extends StatelessWidget {
  const _LineChart(this.days);

  final List<dynamic> days;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    // Days go from left to right in both languages.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        spacing: 6,
        children: [
          Row(children: [for (final day in days) Expanded(child: Text('${day['count']}', textAlign: TextAlign.center, style: appText(fontSize: 12, fontWeight: FontWeight.w700)))]),
          SizedBox(
            height: 120,
            width: double.infinity,
            child: CustomPaint(painter: _LinePainter([for (final day in days) day['count'] as int], palette.link, palette.card)),
          ),
          Row(
            children: [
              for (final day in days)
                Expanded(
                  child: Text(DateFormat('d/M').format(DateTime.parse(day['date'])), textAlign: TextAlign.center, style: TextStyle(color: palette.muted, fontSize: 11)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.counts, this.color, this.background);

  final List<int> counts;
  final Color color;
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 8.0;
    final most = max(1, counts.fold(0, max));
    final step = size.width / counts.length;
    final points = [
      for (final (i, count) in counts.indexed) Offset(step * (i + 0.5), size.height - pad - count / most * (size.height - pad * 2)),
    ];
    if (points.isEmpty) return;
    final area = Path()
      ..moveTo(points.first.dx, size.height)
      ..addPolygon([Offset(points.first.dx, size.height), ...points, Offset(points.last.dx, size.height)], true);
    canvas.drawPath(area, Paint()..color = color.withValues(alpha: 0.12));
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(Path()..addPolygon(points, false), line);
    for (final point in points) {
      canvas.drawCircle(point, 5, Paint()..color = background);
      canvas.drawCircle(point, 5, line);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.counts != counts || old.color != color;
}
