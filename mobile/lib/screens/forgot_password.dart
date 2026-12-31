import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/validators.dart';
import '../widgets/auth_page.dart';
import '../widgets/common.dart';

/// Asks for a reset link. The link in the email opens the website, where the new password is chosen.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _sent = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() { _busy = true; _error = null; });
    try {
      await api('/auth/forgot-password', method: 'POST', body: {'email': _email.text.trim()});
      if (mounted) setState(() => _sent = true);
    } on ApiError catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthPage(
        title: t('Forgot password', 'نسيت كلمة السر'),
        subtitle: _sent
            ? null
            : t('Enter your account email and we will send you a reset link.', 'اكتب إيميل حسابك وهنبعتلك لينك تغيّر بيه كلمة السر.'),
        children: [
          if (_sent)
            Notice(
              t('If this email is linked to an account, we sent it a reset link. The link works for 30 minutes.',
                  'لو الإيميل ده مربوط بحساب، بعتنا عليه لينك لتغيير كلمة السر. اللينك صالح 30 دقيقة.'),
              type: NoticeType.success,
            )
          else
            Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [
                  LabeledField(label: t('Email', 'البريد الإلكتروني'), controller: _email, leftToRight: true, keyboard: TextInputType.emailAddress, validator: validateEmail, onSubmitted: _submit),
                  if (_error != null) Notice(_error!),
                  FilledButton(onPressed: _busy ? null : _submit, child: Text(t('Send link', 'ابعت اللينك'))),
                ],
              ),
            ),
          const SizedBox(height: 8),
          TextButton(onPressed: () => Navigator.pop(context), child: Text(t('Back to sign in', 'الرجوع لتسجيل الدخول'))),
        ],
      );
}
