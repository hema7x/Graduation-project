import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'app_state.dart';

const _statuses = {
  'UNDER_REVIEW': ('Under review', 'قيد المراجعة', Color(0xFFD97706)),
  'ASSIGNED': ('Assigned', 'تم التعيين', Color(0xFF2563EB)),
  'IN_PROGRESS': ('In progress', 'قيد التنفيذ', Color(0xFF7C3AED)),
  'PENDING_VERIFICATION': ('Pending verification', 'في انتظار التحقق', Color(0xFF0891B2)),
  'AWAITING_CONFIRMATION': ('Awaiting your confirmation', 'في انتظار تأكيدك', Color(0xFFEA580C)),
  'RESOLVED': ('Resolved', 'تم الحل', Color(0xFF059669)),
  'RETURNED_TO_ADMIN': ('Returned to admin', 'معادة للأدمن', Color(0xFF64748B)),
  'REJECTED': ('Rejected', 'مرفوض', Color(0xFFDC2626)),
};

const _issues = {
  'ROAD_DAMAGE': ('Road damage (street potholes)', 'تلف الطرق (حفر الشوارع)', Icons.construction, Color(0xFFE11D48)),
  'WATER_LEAKAGE': ('Water leakage', 'تسرب المياه', Icons.water_drop_outlined, Color(0xFF2563EB)),
  'GARBAGE_ACCUMULATION': ('Garbage accumulation', 'تراكم القمامة', Icons.delete_outline, Color(0xFFD97706)),
};

const _priorities = {
  'LOW': ('Low', 'منخفضة', Color(0xFF059669)),
  'MEDIUM': ('Medium', 'متوسطة', Color(0xFFD97706)),
  'HIGH': ('High', 'عالية', Color(0xFFDC2626)),
};

const _verdicts = {
  'GENUINE': ('Genuine', 'حقيقي'),
  'POSSIBLE_FAKE': ('Possible fake', 'احتمال مزيف'),
  'NOT_VERIFIED': ('Not verified', 'غير متحقق'),
};

const _detected = {
  'pothole': ('Pothole', 'حفرة'),
  'puddle': ('Puddle', 'بركة مياه'),
  'garbage': ('Garbage', 'قمامة'),
};

Iterable<String> get statuses => _statuses.keys;
Iterable<String> get issueTypes => _issues.keys;
Iterable<String> get priorities => _priorities.keys;
Iterable<String> get verdicts => _verdicts.keys;

String statusLabel(String status) => status == 'AWAITING_CONFIRMATION' && app.role != 'CITIZEN'
    ? t('Awaiting citizen confirmation', 'في انتظار تأكيد المواطن')
    : t(_statuses[status]!.$1, _statuses[status]!.$2);
Color statusColor(String status) => _statuses[status]!.$3;

String issueLabel(String type) => t(_issues[type]!.$1, _issues[type]!.$2);
IconData issueIcon(String type) => _issues[type]!.$3;
Color issueColor(String type) => _issues[type]!.$4;

String priorityLabel(String priority) => t(_priorities[priority]!.$1, _priorities[priority]!.$2);
Color priorityColor(String priority) => _priorities[priority]!.$3;

String verdictLabel(String verdict) => t(_verdicts[verdict]!.$1, _verdicts[verdict]!.$2);

String detectedLabel(String name) {
  final label = _detected[name];
  return label == null ? name : t(label.$1, label.$2);
}

String formatDate(String? date) =>
    date == null ? '' : DateFormat('d MMM yyyy', app.lang).format(DateTime.parse(date));

String formatDateTime(String? date) =>
    date == null ? '' : DateFormat('d MMM yyyy, h:mm a', app.lang).format(DateTime.parse(date));

/// 72.0 becomes 72, and 72.45 becomes 72.5.
String formatNumber(num value) => NumberFormat('0.#', 'en').format(value);

/// Keeps the order of a text in the other language, like an English address in the Arabic screens.
String isolated(String text) => '\u2068$text\u2069';
