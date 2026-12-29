import { useState } from 'react'
import { Link, useLocation } from 'react-router-dom'
import { api } from '../api/client'
import { Input } from '../components/Fields'
import { useLanguage } from '../context/Language'

export default function ResetPassword() {
  const { t } = useLanguage()
  const token = useLocation().hash.slice(1)
  const [done, setDone] = useState(false)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')

  async function handleSubmit(e) {
    e.preventDefault()
    setError('')
    const data = Object.fromEntries(new FormData(e.target))
    if (data.newPassword !== data.confirmPassword) {
      return setError(t('Passwords do not match', 'كلمتين السر مش زي بعض'))
    }
    setSaving(true)
    try {
      await api('/auth/reset-password', { method: 'POST', body: { ...data, token } })
      setDone(true)
    } catch (err) {
      setError(err.message)
    } finally {
      setSaving(false)
    }
  }

  return (
    <section className="rounded-2xl border border-slate-200 bg-white p-8 shadow-sm">
      <h2 className="mb-5 text-2xl font-extrabold">{t('Choose a new password', 'اختار كلمة سر جديدة')}</h2>
      {done && (
        <p role="status" className="text-sm text-slate-500">
          {t('Your password was changed. You can sign in now.', 'كلمة السر اتغيرت. تقدر تسجل دخولك دلوقتي.')}
        </p>
      )}
      {!done && !token && (
        <p role="alert" className="form-error">
          {t('This link is incomplete. Request a new one.', 'اللينك ده ناقص. اطلب لينك جديد.')}
        </p>
      )}
      {!done && token && (
        <form onSubmit={handleSubmit} className="space-y-4">
          <Input label={t('New password', 'كلمة السر الجديدة')} name="newPassword" type="password"
            autoComplete="new-password" minLength={8} maxLength={100} required />
          <Input label={t('Confirm password', 'تأكيد كلمة السر')} name="confirmPassword" type="password"
            autoComplete="new-password" required />
          {error && <p role="alert" className="form-error">{error}</p>}
          <button className="btn" disabled={saving}>{t('Save password', 'احفظ كلمة السر')}</button>
        </form>
      )}
      <p className="mt-5 flex justify-center gap-4 text-sm font-semibold text-brand">
        <Link to="/">{t('Sign in', 'تسجيل الدخول')}</Link>
        {!done && <Link to="/forgot-password">{t('Request a new link', 'اطلب لينك جديد')}</Link>}
      </p>
    </section>
  )
}
