import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/validators.dart';
import '../widgets/auth_page.dart';
import '../widgets/common.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _form = GlobalKey<FormState>();
  final _fields = {
    for (final name in ['fullName', 'nationalId', 'email', 'mobile', 'username', 'password', 'confirmPassword'])
      name: TextEditingController(),
  };
  int? _governorateId;
  bool _agreed = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (!_agreed) {
      return setState(() => _error = t('Agree to the terms to continue.', 'لازم توافق على الشروط عشان تكمّل.'));
    }
    setState(() { _busy = true; _error = null; });
    try {
      await api('/auth/register', method: 'POST', body: {
        for (final MapEntry(key: name, value: field) in _fields.entries)
          name: name.toLowerCase().contains('password') ? field.text : field.text.trim(),
        'governorateId': _governorateId,
      });
      if (!mounted) return;
      showMessage(context, t('Your account was created. Sign in now.', 'حسابك اتعمل. سجّل دخولك دلوقتي.'));
      Navigator.pop(context);
    } on ApiError catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthPage(
        title: t('Create account', 'إنشاء حساب'),
        subtitle: t('Create a citizen account to start reporting.', 'اعمل حساب مواطن وابدأ بلّغ.'),
        children: [
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                LabeledField(label: t('Full name', 'الاسم بالكامل'), controller: _fields['fullName']),
                LabeledField(label: t('National ID', 'الرقم القومي'), controller: _fields['nationalId'], leftToRight: true, keyboard: TextInputType.number, validator: validateNationalId),
                LabeledField(label: t('Email', 'البريد الإلكتروني'), controller: _fields['email'], leftToRight: true, keyboard: TextInputType.emailAddress, validator: validateEmail),
                LabeledField(label: t('Mobile', 'الموبايل'), controller: _fields['mobile'], leftToRight: true, hint: '01XXXXXXXXX', keyboard: TextInputType.phone, validator: validateMobile),
                GovernorateField(value: _governorateId, onChanged: (value) => _governorateId = value),
                LabeledField(label: t('Username', 'اسم المستخدم'), controller: _fields['username'], leftToRight: true, validator: validateUsername),
                LabeledField(label: t('Password', 'كلمة السر'), controller: _fields['password'], password: true, validator: validatePassword),
                LabeledField(
                  label: t('Confirm password', 'تأكيد كلمة السر'),
                  controller: _fields['confirmPassword'],
                  password: true,
                  validator: (value) => validateSame(value, _fields['password']!.text),
                ),
                CheckboxListTile(
                  value: _agreed,
                  onChanged: (value) => setState(() => _agreed = value!),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  title: Text(t('I agree to the terms of use and privacy policy', 'أوافق على شروط الاستخدام وسياسة الخصوصية'), style: const TextStyle(fontSize: 14)),
                ),
                if (_error != null) Notice(_error!),
                FilledButton(onPressed: _busy ? null : _submit, child: Text(t('Create account', 'إنشاء الحساب'))),
              ],
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('${t('Already have an account?', 'عندك حساب؟')} ${t('Sign in', 'دخول')}'),
          ),
        ],
      );
}
