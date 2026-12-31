import 'app_state.dart';

// The same rules as the backend. Each returns the message to show, or null.

String? _matches(String value, String pattern, String en, String ar) =>
    RegExp('^$pattern\$').hasMatch(value.trim()) ? null : t(en, ar);

String? validateNationalId(String value) =>
    _matches(value, '[0-9]{14}', 'The national ID has 14 digits', 'الرقم القومي 14 رقم');

String? validateMobile(String value) =>
    _matches(value, '01[0-9]{9}', 'The mobile number is 11 digits and starts with 01', 'رقم الموبايل 11 رقم ويبدأ بـ 01');

String? validateEmail(String value) =>
    _matches(value, r'[^\s@]+@[^\s@]+\.[^\s@]+', 'This email is not correct', 'الإيميل ده مش صحيح');

String? validateUsername(String value) => _matches(value, '[A-Za-z0-9._]{3,50}',
    'At least 3 English letters or numbers, without spaces', '3 حروف إنجليزي أو أرقام على الأقل، من غير مسافات');

String? validatePassword(String value) =>
    value.length < 8 ? t('At least 8 characters', '8 حروف أو أرقام على الأقل') : null;

String? validateSame(String value, String password) =>
    value == password ? null : t('Passwords do not match', 'كلمتين السر مش زي بعض');
