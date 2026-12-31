import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'admin_dashboard.dart';
import 'admin_menu.dart';
import 'admin_reports.dart';
import 'citizen_dashboard.dart';
import 'hotspots.dart';
import 'maintenance.dart';
import 'my_reports.dart';
import 'new_report.dart';
import 'notifications.dart';
import 'profile.dart';
import 'report_details.dart';

/// The pages of the signed-in user, with the navigation bar under them.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;
  List<dynamic> _notifications = [];
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _loadNotifications());
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  Future<void> _loadNotifications() async {
    try {
      final list = await api('/notifications');
      if (mounted) setState(() => _notifications = list);
    } on ApiError {
      // The next try is in a few seconds.
    }
  }

  Future<void> _openNotification(Map<String, dynamic> notification) async {
    if (notification['read'] != true) {
      setState(() => notification['read'] = true);
      api('/notifications/${notification['id']}/read', method: 'PATCH').ignore();
    }
    final code = notification['reportCode'];
    if (code != null) await openReport(context, code);
  }

  Future<void> _readAll() async {
    try {
      await api('/notifications/read-all', method: 'PATCH');
      await _loadNotifications();
    } on ApiError catch (error) {
      if (mounted) showMessage(context, error.message);
    }
  }

  List<_Tab> _tabs() {
    final notifications = _Tab(Icons.notifications_outlined, t('Notifications', 'الإشعارات'),
        () => NotificationsPage(items: _notifications, onOpen: _openNotification, onReadAll: _readAll, onRefresh: _loadNotifications));
    final profile = _Tab(Icons.account_circle_outlined, t('Profile', 'حسابي'), () => const ProfilePage());
    final dashboard = t('Dashboard', 'الرئيسية');
    return switch (app.role) {
      'CITIZEN' => [
          _Tab(Icons.grid_view_outlined, dashboard,
              () => CitizenDashboard(onReport: () => setState(() => _tab = 1), onViewAll: () => setState(() => _tab = 2))),
          _Tab(Icons.note_add_outlined, t('New report', 'بلاغ جديد'), () => NewReportPage(onDone: () => setState(() => _tab = 0))),
          _Tab(Icons.description_outlined, t('My reports', 'بلاغاتي'), () => const MyReportsPage()),
          notifications,
          profile,
        ],
      'MAINTENANCE' => [
          _Tab(Icons.grid_view_outlined, dashboard, () => const MaintenanceDashboard()),
          _Tab(Icons.checklist, t('My tasks', 'مهامي'), () => const TasksPage()),
          notifications,
          profile,
        ],
      _ => [
          _Tab(Icons.grid_view_outlined, dashboard, () => const AdminDashboard()),
          _Tab(Icons.description_outlined, t('Reports', 'البلاغات'), () => const AdminReportsPage()),
          _Tab(Icons.map_outlined, t('Map', 'الخريطة'), () => const HotspotsPage()),
          notifications,
          _Tab(Icons.menu, t('More', 'المزيد'), () => const AdminMenu()),
        ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final unread = _notifications.where((n) => n['read'] != true).length;
    final tabs = _tabs();
    return PopScope(
      // The back button goes to the first page before it closes the app.
      canPop: _tab == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _tab = 0);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_tab == 0 ? 'Urban AI' : tabs[_tab].label),
          actions: const [ThemeSwitch(), LanguageSwitch(), SizedBox(width: 8)],
        ),
        body: PageWidth(child: tabs[_tab].page()),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (tab) => setState(() => _tab = tab),
          destinations: [
            for (final tab in tabs)
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: tab.icon == Icons.notifications_outlined && unread > 0,
                  label: Text('$unread'),
                  backgroundColor: danger,
                  textColor: Colors.white,
                  child: Icon(tab.icon),
                ),
                label: tab.label,
              ),
          ],
        ),
      ),
    );
  }
}

class _Tab {
  const _Tab(this.icon, this.label, this.page);

  final IconData icon;
  final String label;
  final Widget Function() page;
}
