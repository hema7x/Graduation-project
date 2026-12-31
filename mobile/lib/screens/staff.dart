import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../core/validators.dart';
import '../widgets/common.dart';
import '../widgets/search_page.dart';

String _roleLabel(String role) => switch (role) {
      'ADMIN' => t('Admin', 'مسؤول'),
      'WORKER' => t('Worker', 'عامل'),
      _ => t('Maintenance', 'الصيانة'),
    };

const _roles = ['WORKER', 'ADMIN', 'MAINTENANCE'];

/// The staff of one role at a time, starting with the workers, or only the maintenance staff.
class StaffPage extends StatefulWidget {
  const StaffPage({super.key, this.maintenance = false});

  final bool maintenance;

  @override
  State<StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends State<StaffPage> {
  late String _role = widget.maintenance ? 'MAINTENANCE' : 'WORKER';
  // Changes after someone is added, so the list is loaded again.
  int _added = 0;

  String get _addTitle => widget.maintenance ? t('Add maintenance staff', 'إضافة عامل صيانة') : t('Add worker', 'إضافة عامل');

  Future<void> _add() async {
    String? added;
    await openPage(context, () => _addTitle, _AddStaff(role: _role, fixedRole: widget.maintenance, onAdded: (role) => added = role));
    if (added == null || !mounted) return;
    // Show the role that was just added, otherwise the new account would not be in the list.
    setState(() { _role = added!; _added++; });
    showMessage(context, t('The account was added', 'الحساب اتضاف'));
  }

  Future<void> _toggle(Map<String, dynamic> user, Future<void> Function() reload) async {
    final bool active = user['active'];
    final done = await confirmRequest(
      context,
      title: active ? t('Deactivate account', 'تعطيل الحساب') : t('Activate account', 'تفعيل الحساب'),
      name: user['fullName'],
      text: active
          ? t('This account will no longer be able to sign in. You can activate it again later.', 'الحساب مش هيقدر يسجل دخول بعد التعطيل، وتقدر تفعّله تاني في أي وقت.')
          : t('This account will be able to sign in again.', 'الحساب هيقدر يسجل دخول تاني.'),
      action: active ? t('Deactivate', 'تعطيل') : t('Activate', 'تفعيل'),
      dangerous: active,
      request: () => api('/admin/staff/${user['id']}/${active ? 'deactivate' : 'activate'}', method: 'PATCH'),
    );
    if (done) await reload();
  }

  @override
  Widget build(BuildContext context) => SearchPage(
        key: ValueKey(_added),
        load: () => apiAll('/admin/staff'),
        hint: t('Search by name, username or mobile', 'ابحث بالاسم أو اسم المستخدم أو الموبايل'),
        textOf: (user) => '${user['fullName']} ${user['username']} ${user['mobile']}',
        where: (user) => user['role'] == _role,
        empty: t('No staff to show', 'مفيش عاملين هنا'),
        top: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: Text(_addTitle)),
            if (!widget.maintenance)
              ChoiceTabs(options: {for (final role in _roles) role: _roleLabel(role)}, value: _role, onChanged: (role) => setState(() => _role = role)),
          ],
        ),
        itemBuilder: (context, user, reload) => _card(context, user, reload),
      );

  Widget _card(BuildContext context, Map<String, dynamic> user, Future<void> Function() reload) {
    final small = TextStyle(color: Palette.of(context).muted, fontSize: 12);
    final bool active = user['active'];
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(user['fullName'], style: appText(fontWeight: FontWeight.w700)),
                Text('${user['username']} · ${user['mobile']}', style: small),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Pill(_role == 'MAINTENANCE' ? (user['team']?['name'] ?? t('No team', 'من غير فريق')) : [_roleLabel(_role), ?user['team']?['name']].join(' · '), brand),
                    if (!active) Pill(t('Inactive', 'متوقف'), danger),
                  ],
                ),
              ],
            ),
          ),
          // Nobody can lock themselves out.
          if (user['id'] != app.user['id'])
            IconButton(
              tooltip: active ? t('Deactivate account', 'تعطيل الحساب') : t('Activate account', 'تفعيل الحساب'),
              color: active ? Theme.of(context).colorScheme.error : const Color(0xFF059669),
              onPressed: () => _toggle(user, reload),
              icon: Icon(active ? Icons.person_off_outlined : Icons.how_to_reg_outlined),
            ),
        ],
      ),
    );
  }
}

class _AddStaff extends StatefulWidget {
  const _AddStaff({required this.role, required this.fixedRole, required this.onAdded});

  final String role;
  final bool fixedRole;
  final ValueChanged<String> onAdded;

  @override
  State<_AddStaff> createState() => _AddStaffState();
}

class _AddStaffState extends State<_AddStaff> with Requests {
  final _form = GlobalKey<FormState>();
  final _fields = {for (final name in ['fullName', 'username', 'email', 'mobile', 'password']) name: TextEditingController()};
  late String _role = widget.role;
  List<dynamic> _teams = [];
  int? _teamId;

  @override
  void initState() {
    super.initState();
    run(() async {
      final teams = await api('/admin/teams');
      if (mounted) setState(() => _teams = teams);
    });
  }

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final done = await run(() => api('/admin/staff', method: 'POST', body: {
          for (final MapEntry(key: name, value: field) in _fields.entries) name: name == 'password' ? field.text : field.text.trim(),
          'role': _role,
          if (_role != 'ADMIN' && _teamId != null) 'teamId': _teamId,
        }));
    if (!done || !mounted) return;
    widget.onAdded(_role);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppCard(
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  if (!widget.fixedRole)
                    ChoiceTabs(options: {for (final role in _roles) role: _roleLabel(role)}, value: _role, onChanged: (role) => setState(() { _role = role; _teamId = null; })),
                  LabeledField(label: t('Full name', 'الاسم بالكامل'), controller: _fields['fullName']),
                  LabeledField(label: t('Username', 'اسم المستخدم'), controller: _fields['username'], leftToRight: true, validator: validateUsername),
                  LabeledField(label: t('Email', 'البريد الإلكتروني'), controller: _fields['email'], leftToRight: true, keyboard: TextInputType.emailAddress, validator: validateEmail),
                  LabeledField(label: t('Mobile', 'الموبايل'), controller: _fields['mobile'], leftToRight: true, hint: '01XXXXXXXXX', keyboard: TextInputType.phone, validator: validateMobile),
                  LabeledField(label: t('Password', 'كلمة السر'), controller: _fields['password'], password: true, validator: validatePassword),
                  if (_role != 'ADMIN')
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FieldLabel(t('Team', 'الفريق')),
                        DropdownButtonFormField<int?>(
                          key: ValueKey(_role),
                          initialValue: _teamId,
                          isExpanded: true,
                          items: [
                            DropdownMenuItem(value: null, child: Text(t('No team for now', 'من غير فريق دلوقتي'))),
                            for (final team in _teams)
                              if (team['memberRole'] == _role) DropdownMenuItem(value: team['id'] as int, child: Text(team['name'], overflow: TextOverflow.ellipsis)),
                          ],
                          onChanged: (value) => _teamId = value,
                        ),
                      ],
                    ),
                  if (error != null) Notice(error!),
                  FilledButton(onPressed: busy ? null : _submit, child: Text(t('Add', 'إضافة'))),
                ],
              ),
            ),
          ),
        ],
      );
}
