import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/labels.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/search_page.dart';
import 'admin_dashboard.dart';

/// Whether a team is for workers or for maintenance staff.
String _teamType(String role) => role == 'WORKER' ? t('Worker team', 'فريق عمال (Worker)') : t('Maintenance team', 'فريق صيانة');

/// The teams of the governorate.
class TeamsPage extends StatelessWidget {
  const TeamsPage({super.key});

  @override
  Widget build(BuildContext context) => DataPage<List<dynamic>>(
        load: () async => await api('/admin/teams'),
        builder: (context, teams, reload) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            FilledButton.icon(
              onPressed: () async {
                if (await showDialog<bool>(context: context, builder: (_) => const _AddTeam()) == true) await reload();
              },
              icon: const Icon(Icons.add),
              label: Text(t('Add team', 'إضافة فريق')),
            ),
            MoreList(
              items: teams,
              empty: t('No teams yet', 'لسه مفيش فرق'),
              itemBuilder: (team) => AppCard(
                onTap: () async {
                  await openPage(context, () => team['name'], _TeamDetails(team['id']));
                  await reload();
                },
                child: Row(
                  children: [
                    IconBox(issueIcon(team['issueType']), issueColor(team['issueType'])),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(team['name'], style: appText(fontWeight: FontWeight.w700)),
                          Text(_teamType(team['memberRole']), style: appText(color: Palette.of(context).link, fontSize: 12, fontWeight: FontWeight.w600)),
                          Text(issueLabel(team['issueType']), style: TextStyle(color: Palette.of(context).muted, fontSize: 12)),
                          Text(
                            '${t('Members', 'الأعضاء')}: ${team['membersCount']} · ${t('Active tasks', 'مهام نشطة')}: ${team['activeTasks']}',
                            style: TextStyle(color: Palette.of(context).muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Rating(team),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}

class _AddTeam extends StatefulWidget {
  const _AddTeam();

  @override
  State<_AddTeam> createState() => _AddTeamState();
}

class _AddTeamState extends State<_AddTeam> with Requests {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  String _memberRole = 'MAINTENANCE';
  String _type = issueTypes.first;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final done = await run(() => api('/admin/teams', method: 'POST', body: {'name': _name.text.trim(), 'memberRole': _memberRole, 'issueType': _type}));
    if (done && mounted) Navigator.pop(context, true);
  }

  Widget _choice(String label, String value, List<String> values, String Function(String) textOf, ValueChanged<String> onChanged) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FieldLabel(label),
          DropdownButtonFormField<String>(
            initialValue: value,
            isExpanded: true,
            items: [for (final item in values) DropdownMenuItem(value: item, child: Text(textOf(item), overflow: TextOverflow.ellipsis))],
            onChanged: (value) => onChanged(value!),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(t('Add team', 'إضافة فريق')),
        content: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              LabeledField(label: t('Team name', 'اسم الفريق'), controller: _name, maxLength: 150),
              _choice(t('Team type', 'نوع الفريق'), _memberRole, const ['MAINTENANCE', 'WORKER'], _teamType, (value) => _memberRole = value),
              _choice(t('Category', 'نوع المشكلة'), _type, issueTypes.toList(), issueLabel, (value) => _type = value),
              Text('${t('Governorate', 'المحافظة')}: ${governorateName(app.user['governorate'])}'),
              if (error != null) Notice(error!),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(context), child: Text(t('Cancel', 'إلغاء'))),
          FilledButton(onPressed: busy ? null : _submit, child: Text(t('Add', 'إضافة'))),
        ],
      );
}

/// The members of a team. The admin can add people of the team's role to it and take them out.
class _TeamDetails extends StatelessWidget {
  const _TeamDetails(this.id);

  final int id;

  @override
  Widget build(BuildContext context) => DataPage<(Map<String, dynamic>, List<dynamic>)>(
        load: () async {
          final Map<String, dynamic> team = await api('/admin/teams/$id');
          final staff = await apiAll('/admin/staff');
          return (team, staff.where((user) => user['role'] == team['memberRole']).toList());
        },
        builder: (context, page, reload) {
          final (team, staff) = page;
          final members = staff.where((user) => user['team']?['id'] == id).toList();
          final others = staff.where((user) => user['active'] && user['team']?['id'] != id).toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Text('${_teamType(team['memberRole'])} · ${issueLabel(team['issueType'])}', style: TextStyle(color: Palette.of(context).muted)),
              FilledButton.icon(
                onPressed: () async {
                  await showDialog<void>(context: context, builder: (_) => _AddMembers(id, others, forWorkers: team['memberRole'] == 'WORKER'));
                  await reload();
                },
                icon: const Icon(Icons.person_add_outlined),
                label: Text(t('Add members', 'إضافة أعضاء')),
              ),
              CardTitle('${t('Team members', 'أعضاء الفريق')} (${members.length})'),
              MoreList(
                items: members,
                empty: t('No members in this team yet.', 'مفيش أعضاء في الفريق لسه.'),
                itemBuilder: (user) => AppCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [
                            Text(user['fullName'], style: appText(fontWeight: FontWeight.w700)),
                            Text('${user['username']} · ${user['mobile']}', style: TextStyle(color: Palette.of(context).muted, fontSize: 12)),
                            if (!user['active']) Pill(t('Inactive', 'متوقف'), danger),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: t('Remove from team', 'إخراج من الفريق'),
                        color: Theme.of(context).colorScheme.error,
                        onPressed: () => _remove(context, user, reload),
                        icon: const Icon(Icons.person_remove_outlined),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      );

  Future<void> _remove(BuildContext context, Map<String, dynamic> user, Future<void> Function() reload) async {
    final done = await confirmRequest(
      context,
      title: t('Remove from team', 'إخراج من الفريق'),
      name: user['fullName'],
      text: t('The account stays, and you can add it to any team later.', 'الحساب هيفضل موجود، وتقدر تضيفه لأي فريق بعد كده.'),
      action: t('Remove', 'إخراج'),
      dangerous: true,
      request: () => api('/admin/teams/$id/members/${user['id']}', method: 'DELETE'),
    );
    if (done) await reload();
  }
}

class _AddMembers extends StatefulWidget {
  const _AddMembers(this.teamId, this.people, {required this.forWorkers});

  final int teamId;
  final List<dynamic> people;
  final bool forWorkers;

  @override
  State<_AddMembers> createState() => _AddMembersState();
}

class _AddMembersState extends State<_AddMembers> with Requests {
  final _chosen = <int>{};
  String _search = '';

  Future<void> _submit() async {
    final done = await run(() async {
      for (final id in _chosen.toList()) {
        await api('/admin/teams/${widget.teamId}/members/$id', method: 'PUT');
        _chosen.remove(id);
      }
    });
    if (done && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final text = _search.trim().toLowerCase();
    // People without a team come first.
    final matches = [
      for (final hasTeam in [false, true])
        ...widget.people.where((user) =>
            (user['team'] != null) == hasTeam && '${user['fullName']} ${user['username']} ${user['mobile']}'.toLowerCase().contains(text)),
    ];
    return AlertDialog(
      scrollable: true,
      title: Text(t('Add members', 'إضافة أعضاء')),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          if (widget.people.isEmpty)
            Text(widget.forWorkers
                ? t('There are no other workers to add. Add them first from the Workers page.', 'مفيش عمال (Worker) تانيين تضيفهم. ضيفهم الأول من صفحة العمال.')
                : t('There is no other maintenance staff to add. Add them first from the Maintenance page.', 'مفيش عمال صيانة تانيين تضيفهم. ضيفهم الأول من صفحة الصيانة.'))
          else
            TextField(
              onChanged: (value) => setState(() => _search = value),
              decoration: InputDecoration(
                hintText: widget.forWorkers ? t('Search workers', 'ابحث عن العمال') : t('Search maintenance staff', 'ابحث عن عمال الصيانة'),
                prefixIcon: const Icon(Icons.search),
              ),
            ),
          if (widget.people.isNotEmpty && matches.isEmpty) Text(t('No results', 'مفيش نتايج')),
          for (final user in matches)
            CheckboxListTile(
              value: _chosen.contains(user['id']),
              onChanged: busy ? null : (value) => setState(() => value! ? _chosen.add(user['id']) : _chosen.remove(user['id'])),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: Text(user['fullName']),
              subtitle: Text(user['team'] == null
                  ? t('No team', 'من غير فريق')
                  : t('Now in ${user['team']['name']}, will move here', 'دلوقتي في ${user['team']['name']}، وهيتنقل هنا')),
            ),
          if (error != null) Notice(error!),
        ],
      ),
      actions: [
        TextButton(onPressed: busy ? null : () => Navigator.pop(context), child: Text(t('Cancel', 'إلغاء'))),
        FilledButton(
          onPressed: busy || _chosen.isEmpty ? null : _submit,
          child: Text('${t('Add', 'إضافة')}${_chosen.isEmpty ? '' : ' (${_chosen.length})'}'),
        ),
      ],
    );
  }
}
