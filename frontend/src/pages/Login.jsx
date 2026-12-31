import { useState } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import { api } from '../api/client'
import { Input, Governorate } from '../components/Fields'
import { useLanguage } from '../context/Language'

export default function Login() {
  const { t } = useLanguage()
  const navigate = useNavigate()
  const [role, setRole] = useState('citizen')
  const [message, setMessage] = useState(() => {
    if (localStorage.getItem('sessionExpired') !== 'true') return ''
    localStorage.removeItem('sessionExpired')
    return t('Your session expired. Please sign in again.', 'انتهت الجلسة. سجل دخولك من جديد.')
  })
  const roles = [
    ['citizen', t('Citizen', 'مواطن')],
    ['admin', t('Admin', 'مسؤول')],
    ['maintenance', t('Maintenance', 'الصيانة')],
  ]

  async function handleSubmit(e) {
    e.preventDefault()
    setMessage('')
    const { username, password, governorateId } = Object.fromEntries(new FormData(e.target))

    try {
      const signIn = (typedPassword) => api('/auth/login', {
        method: 'POST',
        body: {
          username: username.trim(),
          password: typedPassword,
          role: role.toUpperCase(),
          governorateId: governorateId ? Number(governorateId) : undefined,
        },
      })
      // Copying a password often brings a space with it, so try again without the space.
      const trimmed = password.trim()
      const session = await signIn(password).catch((error) => {
        if (!trimmed || trimmed === password) throw error
        return signIn(trimmed)
      })
      localStorage.removeItem('sessionExpired')
      localStorage.setItem('session', JSON.stringify(session))
      navigate(session.user.role === 'WORKER' ? '/worker' : `/${role}`)
    } catch (error) {
      setMessage(error.message)
    }
  }

  return (
    <>
      <section className="rounded-2xl border border-slate-200 bg-white p-8 shadow-sm">
        <h2 className="text-2xl font-extrabold">{t('Sign in', 'تسجيل الدخول')}</h2>
        <p className="text-sm text-slate-500">
          {t('Welcome back. Choose your role to continue.', 'أهلاً بعودتك. اختار دورك للمتابعة.')}
        </p>

        <div className="my-5 grid grid-cols-3 rounded-xl bg-slate-100 p-1 text-sm font-semibold">
          {roles.map(([id, label]) => (
            <button
              key={id}
              type="button"
              onClick={() => { setRole(id); setMessage('') }}
              className={`rounded-lg py-2.5 ${role === id ? 'bg-white text-brand shadow' : 'text-slate-500'}`}
            >
              {label}
            </button>
          ))}
        </div>

        <form onSubmit={handleSubmit} className="space-y-4">
          <Input label={t('Username', 'اسم المستخدم')} name="username" required />
          <Input label={t('Password', 'كلمة السر')} name="password" type="password" required />
          <Link to="/forgot-password" className="block text-end text-sm font-semibold text-brand">
            {t('Forgot password?', 'نسيت كلمة السر؟')}
          </Link>
          {role !== 'citizen' && <Governorate />}
          <button className="btn">{t('Sign in', 'دخول')}</button>
          {message && <p role="alert" className="form-error text-center">{message}</p>}
        </form>

        {role === 'citizen' && (
          <p className="mt-5 text-center text-sm text-slate-500">
            {t('New to Urban AI?', 'جديد على Urban AI؟')}{' '}
            <Link to="/register" className="font-semibold text-brand">
              {t('Create account', 'إنشاء حساب')}
            </Link>
          </p>
        )}
      </section>
    </>
  )
}
