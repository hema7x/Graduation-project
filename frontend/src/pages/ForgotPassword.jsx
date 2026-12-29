import { useState } from 'react'
import { Link } from 'react-router-dom'
import { api } from '../api/client'
import { Input } from '../components/Fields'
import { useLanguage } from '../context/Language'

export default function ForgotPassword() {
  const { t } = useLanguage()
  const [sent, setSent] = useState(false)
  const [sending, setSending] = useState(false)
  const [error, setError] = useState('')

  async function handleSubmit(e) {
    e.preventDefault()
    setError('')
    setSending(true)
    const { email } = Object.fromEntries(new FormData(e.target))
    try {
      await api('/auth/forgot-password', { method: 'POST', body: { email } })
      setSent(true)
    } catch (err) {
      setError(err.message)
    } finally {
      setSending(false)
    }
  }

  return (
    <section className="rounded-2xl border border-slate-200 bg-white p-8 shadow-sm">
      <h2 className="text-2xl font-extrabold">{t('Forgot password', 'نسيت كلمة السر')}</h2>
      {sent ? (
        <p role="status" className="mt-3 text-sm text-slate-500">
          {t('If this email is linked to an account, we sent it a reset link. The link works for 30 minutes.',
            'لو الإيميل ده مربوط بحساب، بعتنا عليه لينك لتغيير كلمة السر. اللينك صالح 30 دقيقة.')}
        </p>
      ) : (
        <>
          <p className="mb-5 text-sm text-slate-500">
            {t('Enter your account email and we will send you a reset link.',
              'اكتب إيميل حسابك وهنبعتلك لينك تغيّر بيه كلمة السر.')}
          </p>
          <form onSubmit={handleSubmit} className="space-y-4">
            <Input label={t('Email', 'البريد الإلكتروني')} name="email" type="email" autoComplete="email" required />
            {error && <p role="alert" className="form-error">{error}</p>}
            <button className="btn" disabled={sending}>{t('Send link', 'ابعت اللينك')}</button>
          </form>
        </>
      )}
      <p className="mt-5 text-center text-sm">
        <Link to="/" className="font-semibold text-brand">{t('Back to sign in', 'الرجوع لتسجيل الدخول')}</Link>
      </p>
    </section>
  )
}
