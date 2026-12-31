import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/validators.dart';
import '../widgets/common.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _infoForm = GlobalKey<FormState>();
  final _passwordForm = GlobalKey<FormState>();
  final _info = {
    for (final name in ['fullName', 'email', 'mobile']) name: TextEditingController(text: app.user[name]),
  };
  final _passwords = {
    for (final name in ['currentPassword', 'newPassword', 'confirmPassword']) name: TextEditingController(),
  };
  bool _busy = false;
  // The message under each form.
  Notice? _infoResult;
  Notice? _passwordResult;

  @override
  void dispose() {
    for (final field in [..._info.values, ..._passwords.values]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<Notice> _save(Future<void> Function() request) async {
    setState(() { _busy = true; _infoResult = _passwordResult = null; });
    try {
      await request();
      return Notice(t('Saved', 'تم الحفظ'), type: NoticeType.success);
    } on ApiError catch (error) {
      return Notice(error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveInfo() async {
    if (!_infoForm.currentState!.validate()) return;
    final result = await _save(() async => app.updateUser(await api('/users/me', method: 'PATCH', body: {
          for (final MapEntry(key: name, value: field) in _info.entries) name: field.text.trim(),
          'governorateId': app.user['governorate']['id'],
        })));
    if (mounted) setState(() => _infoResult = result);
  }

  Future<void> _savePassword() async {
    if (!_passwordForm.currentState!.validate()) return;
    final result = await _save(() async {
      // The old token stops working, so the new session replaces it.
      app.signIn(await api('/users/me/password', method: 'PATCH', body: {
        for (final MapEntry(key: name, value: field) in _passwords.entries) name: field.text,
      }));
      _passwordForm.currentState?.reset();
      for (final field in _passwords.values) {
        field.clear();
      }
    });
    if (mounted) setState(() => _passwordResult = result);
  }

  @override
  Widget build(BuildContext context) {
    final user = app.user;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        AppCard(
          child: Form(
            key: _infoForm,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                CardTitle(t('Personal information', 'البيانات الشخصية')),
                LabeledField(label: t('Full name', 'الاسم بالكامل'), controller: _info['fullName']),
                LabeledField(label: t('Username', 'اسم المستخدم'), initialValue: user['username'], enabled: false, leftToRight: true),
                LabeledField(label: t('Email', 'البريد الإلكتروني'), controller: _info['email'], leftToRight: true, keyboard: TextInputType.emailAddress, validator: validateEmail),
                LabeledField(label: t('Mobile', 'الموبايل'), controller: _info['mobile'], leftToRight: true, keyboard: TextInputType.phone, validator: validateMobile),
                LabeledField(key: ValueKey(app.lang), label: t('Governorate', 'المحافظة'), initialValue: governorateName(user['governorate']), enabled: false),
                ?_infoResult,
                FilledButton(onPressed: _busy ? null : _saveInfo, child: Text(t('Save changes', 'حفظ التغييرات'))),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          child: Form(
            key: _passwordForm,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                CardTitle(t('Change password', 'تغيير كلمة السر')),
                LabeledField(label: t('Current password', 'كلمة السر الحالية'), controller: _passwords['currentPassword'], password: true),
                LabeledField(label: t('New password', 'كلمة السر الجديدة'), controller: _passwords['newPassword'], password: true, validator: validatePassword),
                LabeledField(
                  label: t('Confirm password', 'تأكيد كلمة السر'),
                  controller: _passwords['confirmPassword'],
                  password: true,
                  validator: (value) => validateSame(value, _passwords['newPassword']!.text),
                ),
                ?_passwordResult,
                FilledButton(onPressed: _busy ? null : _savePassword, child: Text(t('Change password', 'تغيير كلمة السر'))),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(onPressed: app.signOut, icon: const Icon(Icons.logout), label: Text(t('Log out', 'تسجيل الخروج'))),
      ],
    );
  }
}
