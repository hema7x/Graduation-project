import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'admin_reports.dart';
import 'citizens.dart';
import 'profile.dart';
import 'staff.dart';
import 'teams.dart';

/// The pages that do not fit in the navigation bar. A worker sees fewer of them than an admin.
class AdminMenu extends StatelessWidget {
  const AdminMenu({super.key});

  @override
  Widget build(BuildContext context) {
    final pages = <(IconData, String Function(), Widget)>[
      (Icons.fact_check_outlined, () => t('Reports after resolve', 'بلاغات بعد الحل'), const ResolvedPage()),
      if (app.role == 'ADMIN') ...[
        (Icons.people_outline, () => t('Citizens', 'المواطنون'), const CitizensPage()),
        (Icons.badge_outlined, () => t('Workers', 'العاملون'), const StaffPage()),
        (Icons.build_outlined, () => t('Maintenance', 'الصيانة'), const StaffPage(maintenance: true)),
        (Icons.groups_outlined, () => t('Teams', 'الفرق'), const TeamsPage()),
      ],
      (Icons.account_circle_outlined, () => t('Profile', 'الملف الشخصي'), const ProfilePage()),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, (icon, title, page)) in pages.indexed) ...[
                if (i > 0) const Divider(),
                ListTile(
                  leading: IconBox(icon, Palette.of(context).link),
                  title: Text(title(), style: appText(fontWeight: FontWeight.w600)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => openPage(context, title, page),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
