import 'app_state.dart';

/// Part of a backend message, with what to tell the user in English and Arabic. The first match is used.
const _messages = [
  ('invalid credentials', 'The username, password, or governorate is incorrect. Check your details and try again.', 'اسم المستخدم أو كلمة المرور أو المحافظة غير صحيحة. راجع البيانات وحاول تاني.'),
  ('username is already', 'This username is already in use. Choose another one.', 'اسم المستخدم ده مستخدم بالفعل. اختار اسمًا تاني.'),
  ('email is already', 'This email is already linked to an account. Use another email.', 'الإيميل ده مربوط بحساب موجود. استخدم إيميل تاني.'),
  ('national id is already', 'This national ID is already registered.', 'الرقم القومي ده مسجل قبل كده.'),
  ('passwords do not match', 'The passwords do not match. Check both fields.', 'كلمتا المرور مش متطابقتين. راجع الخانتين.'),
  ('current password is incorrect', 'The current password is incorrect.', 'كلمة المرور الحالية غير صحيحة.'),
  ('new password must be different', 'Choose a password different from the current one.', 'اختار كلمة مرور مختلفة عن الحالية.'),
  ('team with this name', 'A team with this name already exists.', 'فريق بنفس الاسم موجود.'),
  ('has no team', 'You are not in a team yet. The admin of your governorate can add you to one.', 'انت لسه مش في فريق. مسؤول المحافظة يقدر يضيفك لفريق.'),
  ('already finished by the team', 'A member of your team already finished this task.', 'حد من فريقك خلّص المهمة دي خلاص.'),
  ('not in this team', 'This person is no longer in this team. Refresh the page.', 'الشخص ده ما بقاش في الفريق. حدّث الصفحة.'),
  ('changed by someone else', 'Someone else changed this at the same moment. The page now shows the latest state.', 'حد تاني عدّل نفس الحاجة في نفس اللحظة. الصفحة دلوقتي فيها آخر حالة.'),
  ('ai analysis', 'The photo analysis is no longer valid. Go back to the details step and continue to analyze it again.', 'تحليل الصورة ما بقاش صالح. ارجع لخطوة التفاصيل وكمّل عشان الصورة تتحلل من جديد.'),
  ('not one we handle', 'This problem is not one we handle. We only accept garbage, water leaks and road damage. If yours is one of these, take a closer photo.', 'المشكلة دي مش تبعنا. إحنا بنستقبل القمامة وتسريب المياه وتلف الطرق بس. لو مشكلتك واحدة منهم، صوّرها من قريب.'),
  ('no problem in this photo', 'There is no problem in this photo, so it cannot be reported. Choose a photo that shows the problem.', 'الصورة دي مفيهاش مشكلة، فمش هينفع تتسجل كبلاغ. اختار صورة باينة فيها المشكلة.'),
  ('photo is not clear', 'The problem in this photo is not clear. Take a closer and clearer photo.', 'المشكلة مش واضحة في الصورة. صوّرها من قريب وبشكل أوضح.'),
  ('inactive', 'This account is inactive. Contact your administrator for help.', 'الحساب ده متوقف. تواصل مع مسؤول النظام للمساعدة.'),
];

const _byStatus = {
  0: ('Could not reach the server. Check your connection and try again.', 'ما قدرناش نوصل للسيرفر. راجع الاتصال وحاول تاني.'),
  400: ('Check the information you entered and try again.', 'راجع البيانات اللي كتبتها وحاول تاني.'),
  401: ('Your sign-in details are incorrect. Check them and try again.', 'بيانات الدخول مش صحيحة. راجعها وحاول تاني.'),
  403: ('You do not have permission to do this.', 'ما عندكش صلاحية تعمل الإجراء ده.'),
  404: ('We could not find what you requested.', 'مش لاقيين الحاجة اللي طلبتها.'),
  409: ('These details conflict with an existing record. Check them and try again.', 'في تعارض مع بيانات مسجلة قبل كده. راجع البيانات وحاول تاني.'),
  413: ('The selected file is too large. Choose a smaller file.', 'الملف حجمه كبير. اختار ملف أصغر.'),
  422: ('The photo could not be analyzed. Choose a clear photo showing one of the supported problems.', 'ما قدرناش نحلل الصورة. اختار صورة واضحة لمشكلة من الأنواع المدعومة.'),
  503: ('The AI service is unavailable. Try again in a moment.', 'خدمة الذكاء الاصطناعي مش شغالة حاليًا. حاول تاني بعد شوية.'),
};

const _fields = {
  'fullName': ('full name', 'الاسم بالكامل'),
  'username': ('username', 'اسم المستخدم'),
  'nationalId': ('national ID', 'الرقم القومي'),
  'email': ('email', 'البريد الإلكتروني'),
  'mobile': ('mobile number', 'رقم الموبايل'),
  'governorateId': ('governorate', 'المحافظة'),
  'password': ('password', 'كلمة السر'),
  'newPassword': ('new password', 'كلمة السر الجديدة'),
  'role': ('role', 'الدور'),
  'teamId': ('team', 'الفريق'),
  'photo': ('photo', 'الصورة'),
  'confirmPassword': ('password confirmation', 'تأكيد كلمة السر'),
};

String friendlyError(int status, String message, Map<String, dynamic> fieldErrors) {
  final text = message.toLowerCase();
  for (final (part, en, ar) in _messages) {
    if (text.contains(part)) return t(en, ar);
  }
  if (fieldErrors.isNotEmpty) {
    final names = fieldErrors.keys.map((key) {
      final label = _fields[key];
      return label == null ? key : t(label.$1, label.$2);
    }).join(t(', ', '، '));
    return t('Please check these fields: $names.', 'راجع البيانات دي: $names.');
  }
  final known = _byStatus[status];
  if (known != null) return t(known.$1, known.$2);
  return t('Something went wrong. Please try again in a moment.', 'حصلت مشكلة، جرّب تاني بعد شوية.');
}
