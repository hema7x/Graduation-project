import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/labels.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key, required this.items, required this.onOpen, required this.onReadAll, required this.onRefresh});

  final List<dynamic> items;
  final ValueChanged<Map<String, dynamic>> onOpen;
  final VoidCallback onReadAll;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (items.any((n) => n['read'] != true))
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(onPressed: onReadAll, child: Text(t('Mark all as read', 'تحديد الكل كمقروء'))),
            ),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                if (items.isEmpty) Padding(padding: const EdgeInsets.all(48), child: Text(t('No notifications', 'مفيش إشعارات'))),
                for (final (i, n) in items.indexed) ...[
                  if (i > 0) const Divider(),
                  ListTile(
                    onTap: () => onOpen(n),
                    leading: const IconBox(Icons.notifications_outlined, brand),
                    title: Text(n['message'],
                        // The server writes the messages in English.
                        textDirection: TextDirection.ltr,
                        textAlign: app.arabic ? TextAlign.right : TextAlign.left,
                        style: appText(fontSize: 14, fontWeight: n['read'] == true ? FontWeight.w400 : FontWeight.w700)),
                    subtitle: Text(formatDateTime(n['createdAt']), style: TextStyle(color: palette.muted, fontSize: 12)),
                    trailing: n['read'] == true ? null : Icon(Icons.circle, size: 10, color: palette.link),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
