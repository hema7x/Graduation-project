import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../widgets/auth_page.dart';
import '../widgets/common.dart';
import 'forgot_password.dart';
import 'register.dart';
import 'server_address.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  String _role = 'CITIZEN';
  int? _governorateId;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (app.sessionExpired) _error = t('Your session expired. Please sign in again.', 'انتهت الجلسة. سجل دخولك من جديد.');
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<dynamic> _signIn(String password) => api('/auth/login', method: 'POST', body: {
        'username': _username.text.trim(),
        'password': password,
        'role': _role,
        if (_role != 'CITIZEN') 'governorateId': _governorateId,
      });

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() { _busy = true; _error = null; });
    final password = _password.text;
    final trimmed = password.trim();
    try {
      dynamic session;
      try {
        session = await _signIn(password);
      } on ApiError catch (error) {
        // Copying a password often brings a space with it, so try again without the space.
        if (error.status != 401 || trimmed == password || trimmed.isEmpty) rethrow;
        session = await _signIn(trimmed);
      }
      app.signIn(session);
    } on ApiError catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _open(Widget page) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final roles = {
      'CITIZEN': t('Citizen', 'مواطن'),
      'ADMIN': t('Admin', 'مسؤول'),
      'MAINTENANCE': t('Maintenance', 'الصيانة'),
    };
    return AuthPage(
      title: t('Sign in', 'تسجيل الدخول'),
      subtitle: t('Welcome back. Choose your role to continue.', 'أهلاً بعودتك. اختار دورك للمتابعة.'),
      children: [
        ChoiceTabs(options: roles, value: _role, onChanged: (role) => setState(() { _role = role; _error = null; })),
        const SizedBox(height: 20),
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                LabeledField(label: t('Username', 'اسم المستخدم'), controller: _username, leftToRight: true, autofill: AutofillHints.username),
                LabeledField(label: t('Password', 'كلمة السر'), controller: _password, password: true, autofill: AutofillHints.password, onSubmitted: _submit),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: () => _open(const ForgotPasswordPage()),
                    child: Text(t('Forgot password?', 'نسيت كلمة السر؟')),
                  ),
                ),
                if (_role != 'CITIZEN')
                  GovernorateField(key: ValueKey(serverUrl), value: _governorateId, onChanged: (value) => setState(() => _governorateId = value)),
                FilledButton(onPressed: _busy ? null : _submit, child: Text(t('Sign in', 'دخول'))),
                if (_error != null) Notice(_error!),
              ],
            ),
          ),
        ),
        if (_role == 'CITIZEN')
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(t('New to Urban AI?', 'جديد على Urban AI؟'), style: TextStyle(color: palette.muted)),
                TextButton(onPressed: () => _open(const RegisterPage()), child: Text(t('Create account', 'إنشاء حساب'))),
              ],
            ),
          ),
        // The website always knows its server.
        if (!kIsWeb)
          TextButton.icon(
            onPressed: () => showDialog<void>(context: context, builder: (_) => const ServerAddress()),
            icon: const Icon(Icons.dns_outlined, size: 18),
            label: Text(t('Server address', 'عنوان السيرفر')),
          ),
      ],
    );
  }
}
