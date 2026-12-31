import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/labels.dart';
import '../core/theme.dart';
import 'common.dart';

/// A report in a list. The [details] are for the admin.
class ReportCard extends StatelessWidget {
  const ReportCard(this.report, {super.key, required this.onTap, this.details = false});

  final Map<String, dynamic> report;
  final VoidCallback onTap;
  final bool details;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final small = TextStyle(color: palette.muted, fontSize: 12);
    return AppCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IgnorePointer(child: ReportPhoto(report['photoUrl'], width: 72, height: 72)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    Text(report['code'], style: appText(color: palette.link, fontWeight: FontWeight.w700)),
                    Pill(priorityLabel(report['priority']), priorityColor(report['priority'])),
                  ],
                ),
                Text(issueLabel(report['issueType']), style: appText(fontWeight: FontWeight.w600)),
                Text(isolated(report['streetOrLandmark']), maxLines: 1, overflow: TextOverflow.ellipsis, style: small),
                if (details) ...[
                  Text('${report['citizenName']} · ${formatDate(report['createdAt'])}', style: small),
                  Text('${verdictLabel(report['aiVerdict'])} · ${t('Supporters', 'المؤيدون')}: ${report['supporters']}', style: small),
                ],
                Pill.status(report['status']),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The photos before and after a repair, side by side.
class BeforeAfter extends StatelessWidget {
  const BeforeAfter({super.key, required this.before, required this.after});

  final Widget before;
  final Widget after;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          for (final (label, photo) in [(t('Before', 'قبل'), before), (t('After', 'بعد'), after)])
            Expanded(
              child: Column(
                spacing: 6,
                children: [
                  Text(label, style: appText(fontWeight: FontWeight.w600)),
                  SizedBox(height: 160, width: double.infinity, child: photo),
                ],
              ),
            ),
        ],
      );
}

/// The two photos of a repair with the AI's opinion under them.
class RepairComparison extends StatelessWidget {
  const RepairComparison({super.key, required this.before, required this.after, this.decision, this.score, this.checking = false, this.hint});

  final Widget before;
  final Widget after;
  final String? decision;
  final num? score;
  final bool checking;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (color, result, text) = switch (decision) {
      'LOOKS_FIXED' => (const Color(0xFF059669), t('Fixed', 'اتصلحت'), t('The problem no longer appears in the after photo.', 'المشكلة مش ظاهرة في صورة بعد الإصلاح.')),
      'PROBLEM_STILL_VISIBLE' => (danger, t('Not fixed', 'ما اتصلحتش'), t('The problem still appears in the after photo.', 'المشكلة لسه ظاهرة في صورة بعد الإصلاح.')),
      'SAME_PHOTO' => (danger, t('Not fixed', 'ما اتصلحتش'), t('The after photo looks the same as the before photo.', 'صورة بعد الإصلاح شكلها نفس صورة قبل الإصلاح.')),
      'NEEDS_REVIEW' => (const Color(0xFFD97706), t('Needs review', 'محتاجة مراجعة'), t('The AI could not decide. Compare the photos yourself.', 'الـ AI ما قدرش يحدد. قارن الصورتين بنفسك.')),
      _ => (const Color(0xFF64748B), t('Not available', 'مش متاح'), t('There is no AI opinion for this photo. Compare the photos yourself.', 'مفيش رأي من الـ AI للصورة دي. قارن الصورتين بنفسك.')),
    };
    final percent = score == null ? t('Not available', 'مش متاحة') : '${formatNumber(score!)}%';
    return AppCard(
      color: palette.soft,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Text(t('AI repair check', 'فحص الإصلاح بالـ AI'), style: appText(fontWeight: FontWeight.w700)),
          BeforeAfter(before: before, after: after),
          if (checking)
            Text(t('Comparing the two photos…', 'بنقارن الصورتين…'))
          else ...[
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('${t('Repaired', 'نسبة التصليح')}: $percent', style: appText(fontWeight: FontWeight.w700)),
                Pill(result, color),
              ],
            ),
            Text(text),
          ],
          if (hint != null) Text(hint!, style: TextStyle(color: palette.muted, fontSize: 12)),
        ],
      ),
    );
  }
}
