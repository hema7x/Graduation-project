import { mock } from './mock'

const USE_MOCK = import.meta.env.VITE_USE_MOCK === 'true'

function friendlyError(message, status, fieldErrors) {
  const arabic = localStorage.getItem('lang') === 'ar'
  const say = (en, ar) => arabic ? ar : en
  const raw = String(message || '').trim()
  const normalized = raw.toLowerCase()
  const hasFieldErrors = fieldErrors && Object.keys(fieldErrors).length > 0

  if (normalized.includes('invalid credentials') || normalized.includes('wrong username, password'))
    return say('The username, password, or governorate is incorrect. Check your details and try again.',
      'اسم المستخدم أو كلمة المرور أو المحافظة غير صحيحة. راجع البيانات وحاول تاني.')
  if (normalized.includes('username is already') || normalized.includes('username already'))
    return say('This username is already in use. Choose another one.', 'اسم المستخدم ده مستخدم بالفعل. اختار اسمًا تاني.')
  if (normalized.includes('email is already'))
    return say('This email is already linked to an account. Use another email.', 'الإيميل ده مربوط بحساب موجود. استخدم إيميل تاني.')
  if (normalized.includes('national id is already'))
    return say('This national ID is already registered.', 'الرقم القومي ده مسجل قبل كده.')
  if (normalized.includes('passwords do not match'))
    return say('The passwords do not match. Check both fields.', 'كلمتا المرور مش متطابقتين. راجع الخانتين.')
  if (normalized.includes('current password is incorrect'))
    return say('The current password is incorrect.', 'كلمة المرور الحالية غير صحيحة.')
  if (normalized.includes('new password must be different'))
    return say('Choose a password different from the current one.', 'اختار كلمة مرور مختلفة عن الحالية.')
  if (normalized.includes('team with this name'))
    return say('A team with this name already exists.', 'فريق بنفس الاسم موجود.')
  if (normalized.includes('has no team'))
    return say('You are not in a team yet. The admin of your governorate can add you to one.', 'انت لسه مش في فريق. مسؤول المحافظة يقدر يضيفك لفريق.')
  if (normalized.includes('already finished by the team'))
    return say('A member of your team already finished this task.', 'حد من فريقك خلّص المهمة دي خلاص.')
  if (normalized.includes('changed by someone else'))
    return say('Someone else changed this at the same moment. The page now shows the latest state.', 'حد تاني عدّل نفس الحاجة في نفس اللحظة. الصفحة دلوقتي فيها آخر حالة.')
  if (normalized.includes('not in this team'))
    return say('This person is no longer in this team. Refresh the page.', 'الشخص ده ما بقاش في الفريق. حدّث الصفحة.')
  if (normalized.includes('ai analysis'))
    return say('The photo analysis is no longer valid. Go back to the details step and continue to analyze it again.',
      'تحليل الصورة ما بقاش صالح. ارجع لخطوة التفاصيل وكمّل عشان الصورة تتحلل من جديد.')
  if (normalized.includes('reset link is invalid'))
    return say('This link is invalid or has expired. Request a new one.', 'اللينك ده غير صالح أو انتهت صلاحيته. اطلب لينك جديد.')
  if (hasFieldErrors) {
    const labels = {
      fullName: say('full name', 'الاسم بالكامل'), username: say('username', 'اسم المستخدم'),
      nationalId: say('national ID', 'الرقم القومي'), email: say('email', 'البريد الإلكتروني'),
      mobile: say('mobile number', 'رقم الموبايل'), governorateId: say('governorate', 'المحافظة'),
      password: say('password', 'كلمة المرور'), confirmPassword: say('password confirmation', 'تأكيد كلمة المرور'),
      newPassword: say('new password', 'كلمة المرور الجديدة'),
      role: say('role', 'الدور'), teamId: say('team', 'الفريق'), photo: say('photo', 'الصورة'),
    }
    const fields = Object.keys(fieldErrors).map((field) => labels[field] || field).join(', ')
    return arabic ? `راجع البيانات دي: ${fields}.` : `Please check these fields: ${fields}.`
  }
  if (normalized.includes('request validation failed'))
    return say('Some details are missing or invalid. Check the form and try again.',
      'في بيانات ناقصة أو مكتوبة بشكل غير صحيح. راجع الخانات وحاول تاني.')
  if (normalized.includes('governorate'))
    return say('Choose the correct governorate for this account.', 'اختار المحافظة الصحيحة للحساب.')
  if (normalized.includes('team') && (normalized.includes('required') || normalized.includes('belong')))
    return say('Choose a valid maintenance team for this account.', 'اختار فريق الصيانة المناسب للحساب.')
  if (normalized.includes('not one we handle'))
    return say('This problem is not one we handle. We only accept garbage, water leaks and road damage. If yours is one of these, take a closer photo.',
      'المشكلة دي مش تبعنا. إحنا بنستقبل القمامة وتسريب المياه وتلف الطرق بس. لو مشكلتك واحدة منهم، صوّرها من قريب.')
  if (normalized.includes('no problem in this photo'))
    return say('There is no problem in this photo, so it cannot be reported. Choose a photo that shows the problem.',
      'الصورة دي مفيهاش مشكلة، فمش هينفع تتسجل كبلاغ. اختار صورة باينة فيها المشكلة.')
  if (normalized.includes('photo is not clear'))
    return say('The problem in this photo is not clear. Take a closer and clearer photo.',
      'المشكلة مش واضحة في الصورة. صوّرها من قريب وبشكل أوضح.')
  if (status === 422)
    return say('The photo could not be analyzed. Choose a clear photo showing one of the supported problems.',
      'ما قدرناش نحلل الصورة. اختار صورة واضحة لمشكلة من الأنواع المدعومة.')
  if (status === 503)
    return say('The AI service is unavailable. Start it and try again.', 'خدمة الذكاء الاصطناعي مش شغالة حاليًا. شغّلها وحاول تاني.')
  if (normalized.includes('inactive'))
    return say('This account is inactive. Contact your administrator for help.', 'الحساب ده متوقف. تواصل مع مسؤول النظام للمساعدة.')
  if (normalized.includes('not found'))
    return say('We could not find that item. Refresh the page and try again.', 'مش لاقيين البيانات دي. حدّث الصفحة وحاول تاني.')
  if (normalized.includes('unexpected error') || status >= 500 || status === 0)
    return say('Something went wrong. Please try again in a moment.', 'حصلت مشكلة، جرّب تاني بعد شوية.')
  if (status === 401)
    return say('Your sign-in details are incorrect. Check them and try again.', 'بيانات الدخول مش صحيحة. راجعها وحاول تاني.')
  if (status === 403)
    return say('You do not have permission to do this.', 'ما عندكش صلاحية تعمل الإجراء ده.')
  if (status === 404)
    return say('We could not find what you requested.', 'مش لاقيين الحاجة اللي طلبتها.')
  if (status === 409)
    return say('These details conflict with an existing record. Check them and try again.', 'في تعارض مع بيانات مسجلة قبل كده. راجع البيانات وحاول تاني.')
  if (status === 400)
    return say('Check the information you entered and try again.', 'راجع البيانات اللي كتبتها وحاول تاني.')
  if (status === 413)
    return say('The selected file is too large. Choose a smaller file.', 'الملف حجمه كبير. اختار ملف أصغر.')
  return say('We could not complete the request. Please try again.', 'ما قدرناش نكمل الطلب. حاول تاني.')
}

function makeFriendlyError(message, status, fieldErrors) {
  const error = new Error(friendlyError(message, status, fieldErrors))
  error.status = status
  error.fieldErrors = fieldErrors
  return error
}

export const getSession = () => {
  const session = JSON.parse(localStorage.getItem('session') || 'null')
  return session && new Date(session.expiresAt) > new Date() ? session : null
}

function normalizeResponse(value) {
  if (Array.isArray(value)) return value.map(normalizeResponse)
  if (!value || typeof value !== 'object') return value

  const result = Object.fromEntries(Object.entries(value).map(([key, item]) => [key, normalizeResponse(item)]))
  if (result.latitude !== undefined) result.lat = result.latitude
  if (result.longitude !== undefined) result.lng = result.longitude
  if (result.team?.name) result.teamName = result.team.name
  if (result.afterPhotoUrl) result.photoUrl = result.afterPhotoUrl
  if (result.date && result.count !== undefined) result.label = result.date
  return result
}

async function request(path, { body, ...options } = {}) {
  if (USE_MOCK) {
    try {
      return await mock(path, { body, ...options })
    } catch (error) {
      throw makeFriendlyError(error.message, error.status, error.fieldErrors)
    }
  }

  const token = getSession()?.accessToken
  const isFormData = body instanceof FormData
  let res
  try {
    res = await fetch(`/api${path}`, {
      ...options,
      headers: {
        ...(body && !isFormData && { 'Content-Type': 'application/json' }),
        ...(token && { Authorization: `Bearer ${token}` }),
      },
      body: body && (isFormData ? body : JSON.stringify(body)),
    })
  } catch {
    throw makeFriendlyError('', 0)
  }

  if (res.status === 401 && token) {
    localStorage.removeItem('session')
    localStorage.setItem('sessionExpired', 'true')
    if (window.location.pathname !== '/') window.location.assign('/')
  }
  const data = res.status === 204 ? null : await res.json().catch(() => null)
  if (!res.ok) throw makeFriendlyError(data?.message, res.status, data?.fieldErrors)
  return normalizeResponse(data)
}

export async function api(path, options) {
  const data = await request(path, options)
  return Array.isArray(data?.content) ? data.content : data
}

// Loads every page of a paged endpoint, for screens that search and filter in the browser.
export async function apiAll(path) {
  const items = []
  for (let page = 0; ; page += 1) {
    const data = await request(`${path}?page=${page}&size=100`)
    if (!Array.isArray(data?.content)) return data
    items.push(...data.content)
    if (data.last) return items
  }
}
